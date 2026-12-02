# 03. Social Media Content Factory — Multi-Platform AI Publisher & Auto-Responder

## 1. المشكلة التجارية التي يحلها (Business Problem)
صنّاع المحتوى والمطورون يحتاجون لنشر نفس المشروع أو الفكرة على **6 منصات مختلفة** (TikTok, YouTube, Instagram, X, Facebook, LinkedIn)، لكن كل منصة لها شروط طول نص، صيغة وسائط، وأسلوب كتابة مختلف (مثلاً LinkedIn يقلل الوصول إذا وُضعت الروابط داخل النص، وX محدود بـ 280 حرفاً). بالإضافة إلى صعوبة الرد على التعليقات والرسائل الخاصة مع تذكر سياق كل منشور.

**الحل:** مصنع محتوى مؤتمت بالكامل يرفع الوسائط، يوزع النشر على **6 وكلاء ذكاء اصطناعي متخصصين**، يؤرشف ملخص كل منشور في Google Sheets، ثم يرد تلقائياً على التعليقات والرسائل الخاصة بوعي كامل بمحتوى البوست الأصلي.

---

## 2. رحلة العمل من البداية للنهاية (End-to-End Workflow)
1. **رفع الوسائط وتجهيز السياق (`Webhook` للصور / `Webhook1` للفيديو):**
   - يفصل الصور أو الفيديو عن ملف السياق النصي (`Extract from File`).
   - يطلب روابط رفع موقّعة من Zernio (`/api/v1/media/presign`)، يرفع الملفات بـ `PUT`، ويجمع `publicUrls`.
   - يقسم المهام حسب المنصات المطلوبة ويرسلها لمحرك التوزيع (`Webhook2`).
2. **التوزيع والنشر عبر 6 وكلاء (`Webhook2` → `Switch`):**
   - يوحّد أسماء المنصات بالعربية والإنجليزية (`Code in JavaScript10`)، ويوجه كل طلب لوكيل المنصة المخصص.
   - بعد النشر، يسجل `Code in JavaScript12` النتيجة (`postId`, `platform`, `status`, `summary`) في Google Sheets.
3. **الرد التلقائي الواعي بالسياق (`Webhook3` → `AI Agent`):**
   - يستقبل إشعارات `message.received` و`comment.received`، يتجاهل تعليقات الحساب نفسه (`If1`)، يبحث في Google Sheets عن `summary` البوست المرتبط بـ `postId`، ويرد على الـ DM أو التعليق عبر Zernio API.

---

## 3. Architecture Diagram

```mermaid
flowchart TD
    U1["Webhook: Images + Brief"] --> P1["Presign & PUT to Zernio"] --> M1["Merge URLs + Text + Platforms"]
    U2["Webhook1: Video + Brief"] --> P2["Presign & PUT to Zernio"] --> M2["Merge URLs + Text + Platforms"]
    M1 --> D["Loop & Dispatch to Publish Webhook2"]
    M2 --> D

    D --> N["Normalize Platform (AR/EN)"] --> S{"Switch by Platform"}
    S --> A1["TikTok Agent"]
    S --> A2["YouTube Agent"]
    S --> A3["Instagram Agent"]
    S --> A4["Twitter/X Agent"]
    S --> A5["Facebook Agent"]
    S --> A6["LinkedIn Agent"]
    A1 & A2 & A3 & A4 & A5 & A6 --> LOG["Parse Output & Append to Google Sheets"]

    W3["Webhook3: Inbox / Comment Event"] --> C1{"Own Account?"}
    C1 -- "No" --> GS["Lookup Post Summary in Google Sheets"]
    GS --> R1["Auto-Responder AI Agent (Gemini 3.5 Flash)"]
    R1 <--> MEM["Simple Memory"]
    R1 --> SW1{"Event Type?"}
    SW1 -- "DM" --> DM["Reply DM via Zernio"]
    SW1 -- "Comment" --> CM["Reply Comment via Zernio"]
```

---

## 4. دور كل AI Agent
1. **`TikTok` Agent (`claude-sonnet-4.6`):** يكتب عنواناً مختصراً (80 حرفاً بدون هاشتاجات للصور) أو وصفاً للفيديو وينشر عبر `HTTP Request - image/Video`.
2. **`YouTube` Agent (`claude-sonnet-4.6`):** يولد عنواناً جذاباً (100 حرف)، وصفاً تفصيلياً، ووسوماً (`Tags`) وينشر عبر أداة `Video`.
3. **`Instagram` Agent (`claude-sonnet-4.6`):** يصيغ كابشن تفاعلياً مع إيموجي وهاشتاجات للصور أو الـ Reels.
4. **`Twitter/X` Agent (`claude-sonnet-4.6`):** يختصر الفكرة في تغريدة مركزة بحد أقصى 280 حرفاً (بحد أقصى 4 صور).
5. **`Facebook` Agent (`claude-sonnet-4.6`):** يكتب منشوراً مقروءاً مع خطاف قوي في أول 480 حرفاً قبل زر "عرض المزيد"، أو ينشر Reel.
6. **`linkedin` Agent (`claude-sonnet-4.6`):** يكتب محتوى تقنياً رصيناً بأسلوب Senior Developer، ويضع الروابط في `firstComment` لحماية الوصول (`Reach`).
7. **`AI Agent` للرد التلقائي (`google/gemini-3.5-flash`):** يرد على التعليقات والرسائل بالعامية المصرية الطبيعية أو الإنجليزية مستعيناً بملخص المنشور من Google Sheets وذاكرة المحادثة.

---

## الملفات والإعداد (Files & Setup)
- [`workflow.sanitized.json`](./workflow.sanitized.json) — ملف الـ Workflow المنضف (`64` Node).

**المتطلبات قبل التشغيل:** استبدال `YOUR_N8N_DOMAIN`، `YOUR_GOOGLE_SHEET_ID`، ومعرّفات حسابات `Zernio` و`OpenRouter` و`Google Sheets`.
