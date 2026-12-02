-- ============================================================
-- Restaurant Reservation System — Supabase / PostgreSQL Schema
-- Includes: reservations table, Arabic time formatter, and
-- concurrency-safe reservation processor with alternative slot finder.
-- Idempotent & schema-only (no seed data).
-- ============================================================

-- 1) Reservations Table
CREATE TABLE IF NOT EXISTS public.kx_reservations_q47 (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name text,
  booking_for text,
  number_of_people integer,
  booking_date date,
  start_at timestamp without time zone,
  end_at timestamp without time zone,
  am_pm text,
  booking_type text,
  duration_hours numeric,
  tables_count integer,
  phone text,
  created_at timestamptz DEFAULT now()
);

ALTER TABLE public.kx_reservations_q47 ENABLE ROW LEVEL SECURITY;

-- 2) Arabic Time Formatter
CREATE OR REPLACE FUNCTION public.format_time_arabic_x92(ts timestamp without time zone)
 RETURNS text
 LANGUAGE plpgsql
AS $function$
DECLARE
  h int := extract(hour FROM ts);
  m int := extract(minute FROM ts);
  display_hour int;
  period text;
  minute_part text;
BEGIN
  display_hour := h % 12;
  IF display_hour = 0 THEN display_hour := 12; END IF;

  IF h >= 14 AND h < 18 THEN
    period := 'ظهراً';
  ELSIF h >= 18 AND h < 24 THEN
    period := 'مساءً';
  ELSIF h >= 0 AND h < 2 THEN
    period := 'بعد منتصف الليل';
  ELSE
    period := 'صباحاً';
  END IF;

  IF m = 0 THEN
    minute_part := '';
  ELSE
    minute_part := ':' || lpad(m::text, 2, '0');
  END IF;

  RETURN display_hour::text || minute_part || ' ' || period;
END;
$function$;

-- 3) Main Reservation Processor (Concurrency-Safe via Advisory Lock)
CREATE OR REPLACE FUNCTION public.rz_process_reservation_x92(
  p_name text,
  p_booking_for text,
  p_number_of_people integer,
  p_date date,
  p_hour integer,
  p_am_pm text,
  p_booking_type text,
  p_duration_hours numeric,
  p_tables integer,
  p_phone text,
  p_is_additional_booking boolean DEFAULT false
)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $function$
DECLARE
  v_hour24 int;
  v_start_at timestamp;
  v_end_at timestamp;
  v_closing timestamp;
  v_max_tables int := 10;
  v_max_tables_per_booking int := 8;
  v_opening_hour int := 14;
  v_closing_hour int := 2;
  v_occupied int := 0;
  v_already_registered boolean := false;
  v_errors text[] := array[]::text[];
  v_contact_phone text := '01099887766';
  v_day_open timestamp;
  v_day_close timestamp;
  v_slot_minutes int := 30;
  v_cursor timestamp;
  v_sub timestamp;
  v_slot_ok boolean;
  v_free_starts timestamp[] := array[]::timestamp[];
  v_ranges text[] := array[]::text[];
  v_range_start timestamp;
  v_prev timestamp;
  v_i int;
  v_suggestion_text text := '';
  v_needs_time_suggestion boolean := false;
  v_event_note text := '';
BEGIN
  -- Advisory transaction lock per date prevents concurrent double-booking
  PERFORM pg_advisory_xact_lock(hashtext(p_date::text));

  IF NOT p_is_additional_booking THEN
    SELECT exists (
      SELECT 1 FROM public.kx_reservations_q47 b
      WHERE b.phone = p_phone AND b.booking_date = p_date
    ) INTO v_already_registered;

    IF v_already_registered THEN
      RETURN jsonb_build_object(
        'available', false,
        'reason', 'already_registered',
        'errors', '[]'::jsonb,
        'message', format(
          'يا %s، انت متسجل بالفعل حجز في نفس اليوم ده بنفس رقم الهاتف 🙏' || chr(10) ||
          'لو عايز تعديل الحجز الموجود، كلم خدمة العملاء على %s.' || chr(10) ||
          'ولو عايز تعمل حجز إضافي منفصل في نفس اليوم، اكتب "حجز إضافي" وابعت بياناته معاها في نفس الرسالة.',
          p_name, v_contact_phone
        )
      );
    END IF;
  END IF;

  IF p_phone !~ '^\+20\d{10}$' THEN
    v_errors := array_append(v_errors, 'رقم الهاتف غير صالح (لازم يكون رقم مصري صحيح مكوّن من 11 رقم).');
  END IF;

  IF p_number_of_people > (p_tables * 5) THEN
    v_errors := array_append(v_errors, format(
      'عدد الأفراد (%s) أكبر من طاقة عدد الطاولات المطلوبة (%s طاولة = %s أفراد كحد أقصى). محتاج تطلب %s طاولات على الأقل.',
      p_number_of_people, p_tables, p_tables * 5, ceil(p_number_of_people::numeric / 5)
    ));
  END IF;

  v_hour24 := p_hour;
  IF p_am_pm = 'مساء' AND p_hour <> 12 THEN
    v_hour24 := p_hour + 12;
  ELSIF p_am_pm = 'صباحا' AND p_hour = 12 THEN
    v_hour24 := 0;
  END IF;

  v_start_at := p_date + (v_hour24 || ' hours')::interval;
  v_end_at := v_start_at + (p_duration_hours || ' hours')::interval;

  IF NOT (v_hour24 >= v_opening_hour OR v_hour24 < v_closing_hour) THEN
    v_errors := array_append(v_errors, 'الوقت المطلوب خارج مواعيد العمل. نعمل يومياً من 2 ظهراً حتى 2 صباحاً.');
    v_needs_time_suggestion := true;
  END IF;

  IF v_hour24 >= v_opening_hour THEN
    v_closing := (p_date + 1) + (v_closing_hour || ' hours')::interval;
  ELSE
    v_closing := p_date + (v_closing_hour || ' hours')::interval;
  END IF;

  IF v_end_at > v_closing THEN
    v_errors := array_append(v_errors, format('الحجز لمدة %s ساعات هيمتد لبعد وقت الإغلاق (2 صباحاً).', p_duration_hours));
    v_needs_time_suggestion := true;
  END IF;

  IF p_duration_hours <= 0 OR p_duration_hours > 5 THEN
    v_errors := array_append(v_errors, 'مدة الحجز يجب أن تكون بين ساعة و5 ساعات.');
  END IF;

  IF p_tables < 1 THEN
    v_errors := array_append(v_errors, 'عدد الطاولات يجب أن يكون رقماً صحيحاً واحد على الأقل.');
  ELSIF p_tables > v_max_tables_per_booking THEN
    v_errors := array_append(v_errors, format('لا يمكن حجز أكثر من %s طاولات في طلب واحد. للحجوزات الكبيرة تواصل معنا على %s.', v_max_tables_per_booking, v_contact_phone));
  END IF;

  SELECT coalesce(sum(b.tables_count), 0) INTO v_occupied
  FROM public.kx_reservations_q47 b
  WHERE b.phone <> p_phone
    AND v_start_at < b.end_at AND v_end_at > b.start_at;

  IF (v_occupied + p_tables) > v_max_tables THEN
    v_errors := array_append(v_errors,
      format('الطاولات محجوزة بالكامل في هذا التوقيت (%s من أصل %s مطلوبة).', v_occupied + p_tables, v_max_tables));
    v_needs_time_suggestion := true;
  END IF;

  IF v_needs_time_suggestion THEN
    v_day_open := p_date + (v_opening_hour || ' hours')::interval;
    v_day_close := (p_date + 1) + (v_closing_hour || ' hours')::interval;

    v_cursor := v_day_open;
    WHILE v_cursor + (p_duration_hours || ' hours')::interval <= v_day_close LOOP
      v_slot_ok := true;
      v_sub := v_cursor;
      WHILE v_sub < v_cursor + (p_duration_hours || ' hours')::interval LOOP
        SELECT coalesce(sum(b.tables_count), 0) INTO v_occupied
        FROM public.kx_reservations_q47 b
        WHERE b.phone <> p_phone
          AND v_sub < b.end_at AND (v_sub + (v_slot_minutes || ' minutes')::interval) > b.start_at;
        IF (v_occupied + p_tables) > v_max_tables THEN
          v_slot_ok := false;
          EXIT;
        END IF;
        v_sub := v_sub + (v_slot_minutes || ' minutes')::interval;
      END LOOP;
      IF v_slot_ok THEN
        v_free_starts := array_append(v_free_starts, v_cursor);
      END IF;
      v_cursor := v_cursor + (v_slot_minutes || ' minutes')::interval;
    END LOOP;

    IF array_length(v_free_starts, 1) > 0 THEN
      v_range_start := v_free_starts[1];
      v_prev := v_free_starts[1];
      FOR v_i IN 2..array_length(v_free_starts, 1) LOOP
        IF v_free_starts[v_i] - v_prev > (v_slot_minutes || ' minutes')::interval THEN
          v_ranges := array_append(v_ranges, format('من %s إلى %s',
            public.format_time_arabic_x92(v_range_start), public.format_time_arabic_x92(v_prev + (p_duration_hours || ' hours')::interval)));
          v_range_start := v_free_starts[v_i];
        END IF;
        v_prev := v_free_starts[v_i];
      END LOOP;
      v_ranges := array_append(v_ranges, format('من %s إلى %s',
        public.format_time_arabic_x92(v_range_start), public.format_time_arabic_x92(v_prev + (p_duration_hours || ' hours')::interval)));

      v_suggestion_text := chr(10) || chr(10) || format('✅ الأوقات المتاحة في نفس اليوم لنفس مدة الحجز (%s ساعات):', p_duration_hours) || chr(10) || '- ' || array_to_string(v_ranges, chr(10) || '- ');
    ELSE
      v_suggestion_text := chr(10) || chr(10) || format('للأسف مفيش وقت فاضي كافي في نفس اليوم لنفس عدد الطاولات والمدة المطلوبة. جرب يوم تاني أو كلم الدعم على %s.', v_contact_phone);
    END IF;
  END IF;

  IF array_length(v_errors, 1) > 0 THEN
    RETURN jsonb_build_object(
      'available', false,
      'reason', 'validation_failed',
      'errors', '[]'::jsonb,
      'message', format('عذراً يا %s، لم يتم تأكيد حجزك للأسباب التالية:', p_name) || chr(10) ||
        '- ' || array_to_string(v_errors, chr(10) || '- ') ||
        v_suggestion_text ||
        chr(10) || format('📞 لأي استفسار تواصل معنا على: %s', v_contact_phone)
    );
  END IF;

  IF p_booking_type ~ 'مناسبة|حفل|عيد ميلاد' THEN
    v_event_note := chr(10) || format('📞 هيتم التواصل معاك يا %s بخصوص تجهيزات المناسبة قريباً.', p_name);
  END IF;

  INSERT INTO public.kx_reservations_q47 (
    name, booking_for, number_of_people, booking_date, start_at, end_at,
    am_pm, booking_type, duration_hours, tables_count, phone
  ) VALUES (
    p_name, p_booking_for, p_number_of_people, p_date, v_start_at, v_end_at,
    p_am_pm, p_booking_type, p_duration_hours, p_tables, p_phone
  );

  RETURN jsonb_build_object(
    'available', true,
    'reason', 'ok',
    'errors', '[]'::jsonb,
    'message', format('تم تأكيد حجزك يا %s بنجاح 🎉', p_name) || v_event_note ||
      chr(10) || format('📞 لأي استفسار تواصل معنا على: %s', v_contact_phone)
  );

EXCEPTION
  WHEN OTHERS THEN
    DECLARE
      v_err_context text;
    BEGIN
      GET STACKED DIAGNOSTICS v_err_context = pg_exception_context;
      RETURN jsonb_build_object(
        'available', false,
        'reason', 'system_error',
        'errors', jsonb_build_object(
          'sqlstate', sqlstate,
          'message', sqlerrm,
          'context', v_err_context
        ),
        'message', format('عذراً يا %s، حدث خطأ تقني غير متوقع أثناء معالجة حجزك 🙏 من فضلك حاول مرة أخرى، أو تواصل معنا مباشرة على %s.', p_name, v_contact_phone)
      );
    END;
END;
$function$;
