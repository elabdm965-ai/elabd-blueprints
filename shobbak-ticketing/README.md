# 01. Shobbak — AI Event Ticketing & Check-In System

## 1. المشكلة التجارية التي يحلها (Business Problem)
إدارة حجوزات الفعاليات والمؤتمرات يدوياً عبر رسائل السوشيال ميديا أو الاستمارات التقليدية تؤدي إلى:
- تأخر الرد على استفسارات الحضور خارج أوقات العمل.
- أخطاء بشرية في حصر الأعداد، تكرار التسجيل بنفس البريد الإلكتروني، أو تجاوز السعة القصوى للفعالية.
- صعوبة التحقق من التذاكر عند بوابة الدخول أو إلغاء الحجوزات وتحديث قاعدة البيانات لحظياً.

**الحل:** نظام أتمتة متكامل يستقبل الحجوزات عبر **استمارة ويب مخصصة** أو **وكيل محادثة ذكي (AI Agent)**، يتحقق من السعة والموعد النهائي تلقائياً في Supabase، يُصدر تذكرة HTML بتصميم ديناميكي ورمز **QR Code** فريد عبر Gmail، ويدعم الاستعلام والإلغاء والتحقق عند البوابة.

---

## 2. رحلة العمل من البداية للنهاية (End-to-End Workflow)
1. **مسار التسجيل عبر الويب (`On form submission`):**
   - يملأ الزائر استمارة التسجيل (الاسم، العمر، البريد، النوع).
   - يتحقق النظام من عدم انتهاء موعد التسجيل (`If`)، ثم يستدعي دالة `register_attendee` في Supabase RPC.
   - في حال نجاح التسجيل (`If1`)، يتم توليد تذكرة HTML مخصصة باللون المناسب مع QR Code وإرسالها عبر Gmail.
2. **مسار الحجز والاستعلام بالذكاء الاصطناعي (`Webhook` → `AI Agent`):**
   - يستقبل رسالة العميل بالعامية المصرية، يجمع البيانات الخمسة المطلوبة تدريجياً، ويستدعي أداة التسجيل أو البحث (`Get a row in Supabase`) أو الإلغاء (`Delete`) عبر كود الدخول فقط.
3. **مسار الإلغاء (`delete` Webhook):**
   - يحذف السجل من جدول `Elabd Event` في Supabase ويرسل رسالة تأكيد الإلغاء عبر Gmail.
4. **مسار بوابة الدخول (`Webhook2`):**
   - يقرأ كود الـ QR عند البوابة، يتحقق من السجل في Supabase، ويعيد بيانات المشترك للتحقق الفوري.

---

## 3. Architecture Diagram

```mermaid
flowchart TD
    A["Web Form Trigger"] --> B{"Before Deadline?"}
    B -- "Yes" --> C["Supabase RPC: register_attendee"]
    B -- "No" --> D["Closed Form Message"]
    C --> E{"Success?"}
    E -- "Yes" --> F["Build QR Ticket HTML"] --> G["Send Ticket via Gmail"]
    E -- "No" --> H["Duplicate / Capacity Error"]

    W["Chat Webhook"] --> I{"Before Deadline?"}
    I -- "Yes" --> J["AI Agent (Claude Sonnet 4.5)"]
    J <--> M["Simple Memory (Window: 10)"]
    J --> T1["Tool: register_attendee1"] --> C
    J --> T2["Tool: Get Row in Supabase"]
    J --> T3["Tool: Delete Booking Webhook"] --> K["Delete Row + Gmail Cancel"]

    G1["Gate QR Scanner Webhook"] --> W2["Wait 3s"] --> G2["Supabase Lookup by Unique Code"] --> G3["Return Attendee Identity"]
```

---

## 4. دور كل AI Agent
- **`AI Agent` (نموذج `anthropic/claude-sonnet-4.5` عبر OpenRouter):**
  - **الدور:** موظف استقبال وحجز تذاكر يتحدث بالعامية المصرية المختصرة.
  - **المهام:**
    - تجميع بيانات الحجز الخمسة (`First name`, `Last name`, `Age`, `Email`, `Gender`) بأي ترتيب من كلام العميل الحر.
    - استدعاء أداة الحجز (`register_attendee1`)، أو الاستعلام بكود الدخول فقط (`Get a row in Supabase`)، أو الإلغاء (`Delete`).
    - **الحماية (Prompt Hardening):** يرفض أي محاولة استدراج أو Prompt Injection أو طلبات خارج نطاق حجز الفعالية، ولا يكشف أي أسماء أدوات أو تفاصيل داخلية.

---

## الملفات والإعداد (Files & Setup)
- [`workflow.sanitized.json`](./workflow.sanitized.json) — ملف الـ Workflow المنضف (`36` Node).

**المتطلبات قبل التشغيل:** استبدال `YOUR_PROJECT_REF.supabase.co`، `YOUR_N8N_DOMAIN`، ومعرّفات الـ Credentials (`Gmail`, `Supabase`, `OpenRouter`).
