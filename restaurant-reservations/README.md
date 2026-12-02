# 05. Restaurant Reservation & Review System

## 1. المشكلة التجارية التي يحلها (Business Problem)
إدارة حجوزات الطاولات يدوياً عبر الهاتف أو واتساب تعاني من:
- تضارب الحجوزات في نفس التوقيت (Double Booking) عند تزامن طلبين في نفس اللحظة.
- عدم التزام العملاء بمواعيد العمل، أو اختيار عدد طاولات لا يكفي لعدد الأفراد، أو تجاوز وقت الإغلاق.
- صعوبة متابعة الحجوزات المنتهية، أرشفتها، وطلب تقييم العملاء بعد الزيارة لرفع جودة الخدمة.

**الحل:** نظام حجز ذكي يعمل عبر **واتساب (Twilio)** + **استمارة ويب بديلة**، يعتمد على منطق تحقق محصّن داخل قاعدة بيانات Postgres/Supabase باستخدام `Advisory Locks` لمنع التعارض واقتراح مواعيد بديلة أوتوماتيكياً، مع تنظيف يومي وأرشفة في Google Sheets وطلب تقييم تلقائي.

---

## 2. رحلة العمل من البداية للنهاية (End-to-End Workflow)
1. **استقبال الحجز عبر واتساب (`Webhook` → `AI Agent` → Twilio):**
   - يلتقط رقم العميل تلقائياً من واتساب دون سؤاله، يرحب به، ويرسل له قائمة البيانات المطلوبة (أو رابط الفورم البديل).
   - يفهم إجابات العميل الحرة بأي صيغة ويستدعي دالة `rz_process_reservation_x92` في Supabase.
2. **التحقق الذري في قاعدة البيانات (`schema.sql`):**
   - يغلق اليوم مؤقتاً بـ `pg_advisory_xact_lock` لمنع الحجز المزدوج.
   - يفحص رقم الهاتف المصري، سعة الطاولات (`5` أفراد/طاولة)، ساعات العمل (`2 ظهراً – 2 صباحاً`)، والمدة (`2–5` ساعات).
   - إذا كان التوقيت ممتلئاً، يحسب كل الفترات الفارغة المتاحة كل 30 دقيقة في نفس اليوم ويعرضها بالعربي (`format_time_arabic_x92`).
3. **الحجز عبر الفورم البديل (`فورم المطعم`):**
   - ينسق المدخلات (`صياغة البياانات`)، يستدعي نفس الدالة في Supabase، ويعرض شاشة تأكيد أو اعتذار مع إشعار فوري للإدارة على تيليجرام (`تنبيهات الاداره1`).
4. **التنظيف اليومي والتقييمات (`Schedule Trigger` 8:00 AM):**
   - يجلب الحجوزات التي انتهى تاريخها، يحذفها من الجدول النشط لإبقاء قاعدة البيانات خفيفة، يؤرشفها في Google Sheets، ثم يرسل رسالة تقييم للعميل على واتساب، وإذا رد العميل بتقييم فعلي يرسله للـ فريق على تيليجرام.

---

## 3. Architecture Diagram

```mermaid
flowchart TD
    WA["WhatsApp Webhook (Twilio)"] --> AG["AI Reservation Agent (OpenRouter)"]
    AG <--> MEM["Postgres Chat Memory"]
    AG --> RPC["Supabase RPC: rz_process_reservation_x92"]
    AG --> TG["Tool: Telegram Team Review Alert"]
    AG --> TW["Send WhatsApp Reply (Twilio)"]

    FM["Web Form Trigger"] --> JS1["Validate & Format Payload"] --> RPC2["Supabase RPC: rz_process_reservation_x92"]
    RPC2 --> IF1{"Available?"}
    IF1 -- "Yes" --> OK["Confirm Screen"] --> TGA["Telegram Admin Alert"]
    IF1 -- "No" --> NO["Rejection + Alternative Slots Screen"]

    SCH["Daily Schedule (8:00 AM)"] --> GET["Get Past Reservations"] --> DEL["Delete from Active Table"]
    DEL --> GS["Archive to Google Sheets"] --> JS2["Build Verbatim Review Trigger"] --> AG
```

---

## 4. دور كل AI Agent
- **`AI Agent` (عبر OpenRouter):**
  - **الدور:** موظف حجوزات واستقبال على واتساب + منسق تقييمات ما بعد الزيارة.
  - **المهام:**
    - استخراج بيانات الحجز الـ 9 من كلام العميل الحر (بما فيها تحويل التواريخ النسبية مثل "بكرة") وإرسالها لدالة Supabase بصيغة `p_*` الصارمة.
    - نقل رد قاعدة البيانات الفوري للعميل كما هو (تأكيد أو أسباب الرفض والأوقات البديلة المتاحة).
    - في وضع التقييم (`SYSTEM_SEND_VERBATIM`): إرسال رسالة طلب التقييم حرفياً، وعند رد العميل بتقييم فعلي يلخّصه ويرسله لقناة الفريق الداخلية على تيليجرام مرة واحدة فقط مع شكر العميل بلباقة.

---

## الملفات والإعداد (Files & Setup)
- [`schema.sql`](./schema.sql) — جدول `kx_reservations_q47` + دالتا `format_time_arabic_x92` و`rz_process_reservation_x92`.
- [`workflow.sanitized.json`](./workflow.sanitized.json) — ملف الـ Workflow المنضف (`22` Node).

**المتطلبات قبل التشغيل:** تنفيذ [`schema.sql`](./schema.sql) في Supabase، ثم استبدال معرّفات `Twilio`، `Supabase`، `OpenRouter`، `Postgres`، `Telegram`، و`Google Sheets`.
