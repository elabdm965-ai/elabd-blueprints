# 04. Healthy Bite — Dual AI Ordering, Social Inbox & Comment-to-DM System

> **Live Web App:** [healthy-bite.pages.dev](https://healthy-bite.pages.dev)

## 1. المشكلة التجارية التي يحلها (Business Problem)
مطاعم الوجبات الصحية والاشتراكات اليومية تواجه تحدياً مزدوجاً:
- العملاء يتواصلون عبر عدة قنوات في وقت واحد (**الموقع الإلكتروني، واتساب، ماسنجر، إنستجرام**) ويرسلون رسائل صوتية متقطعة أو صور إيصالات دفع، أو يسألون عن السعرات وتبديل الوجبات.
- عند تدخل موظف خدمة العملاء البشري في المحادثة لتأكيد مصاريف التوصيل أو التعامل مع حالة خاصة، يفقد البوت السياق أو يقاطع الموظف.
- العملاء المعلقون على إعلانات السوشيال ميديا يحتاجون رداً فورياً في الخاص (DM) مع ربط سياق الإعلان بذاكرة الذكاء الاصطناعي.

**الحل:** منظومة ذكاء اصطناعي ثنائية (Dual AI Architecture) تربط تطبيق الويب وقنوات التواصل بقاعدة بيانات Postgres/Supabase، مع تفريغ الصوت، تجميع الرسائل المتلاحقة، تسليم سلس للبشر، وأتمتة Comment-to-DM.

---

## 2. رحلة العمل من البداية للنهاية (End-to-End Workflow)
### أ) مسار الموقع والطلبات (`dual-ai-agent.sanitized.json`)
1. **طلبات الموقع (`Webhook`):** يحفظ الطلب مباشرة في Postgres (`Save Website Order`: جداول `customers`, `orders`, `order_items`) قبل تمريره للـ AI Agent لمنع التكرار، ويرسل تنبيهاً فورياً لتيليجرام إذا فشل الإدخال.
2. **صندوق الوارد الموحّد للسوشيال (`Social Webhook`):**
   - يتحقق أولاً هل الرسالة صادرة من فريق العمل (`Is Outbound?`): يدعم أوامر الإيقاف `#` والتشغيل `##` وردود WhatsApp Business App لإيقاف الـ AI 30 دقيقة وحفظ رد الموظف بعلامة `[خدمة العملاء]`.
   - للرسائل الواردة: إذا كانت **صوتية (`audio`)** يفرغها عبر `google/gemini-2.5-flash`، ثم يمررها لـ `Check AI Paused?`.
   - إذا كان الـ AI نشطاً: يجمع الرسائل المتتالية خلال 8 ثوانٍ (`Insert Social Buffer` → `Wait 8s` → `Flush Social Buffer`) ويمررها لـ `Social Media Agent` مع ملاحظة التسليم البشري (`handover_note`).
   - يرسل الرد النهائي (نص أو صورة وجبة مستخرجة من `[IMAGE_URL:...]`) عبر Zernio API.

### ب) مسار التعليقات إلى الخاص (`comment-to-dm.sanitized.json`)
1. يستقبل `comment.received` ويتجاهل تعليقات الحساب نفسه (`Filter Self & Allowed Accounts`).
2. يرسل عرض الغداء في رسالة خاصة (`Send Private Reply DM` مع `Idempotency-Key`), يرد على التعليق العام، ويضع إعجاباً (`Like Comment`).
3. يجلب نص البوست ومعرف المحادثة (`Fetch Post Context` + `Find DM Conversation`) ويكتب السياق الكامل في `social_chat_buffer` و`social_chat_histories` ليكمل وكيل السوشيال المحادثة بوعي تام.

---

## 3. Architecture Diagram

```mermaid
flowchart TD
    WEB["Website Webhook (Order / Receipt / Chat)"] --> WO{"Is Order?"}
    WO -- "Yes" --> SWO["Postgres: Save Website Order"] --> WA["Website AI Agent (DeepSeek v4.1)"]
    WO -- "No" --> WA
    SWO -. "Error" .-> TE["Telegram Error Alert"]

    SOC["Social Webhook (WA / IG / FB)"] --> OUT{"Is Outbound?"}
    OUT -- "Yes" --> HND["Pause AI 30m + Log Human Reply"]
    OUT -- "No" --> AUD{"Audio?"}
    AUD -- "Yes" --> TR["Gemini 2.5 Flash Transcription"] --> NORM["Normalize Input"]
    AUD -- "No" --> NORM
    NORM --> PAU{"AI Paused?"}
    PAU -- "Yes" --> SAV["Save to History Only"]
    PAU -- "No" --> BUF["8s Debounce Buffer + Handover Context"] --> SA["Social Media Agent (DeepSeek v4.1)"]
    SA --> TOOLS["Tools: Search Menu / Create Order / Attach Receipt / Telegram"]
    SA --> IMG{"Has Image Tag?"}
    IMG -- "Yes" --> ZIMG["Send Image + Text via Zernio"]
    IMG -- "No" --> ZTXT["Send Text via Zernio"]

    CMT["Comment Webhook"] --> FLT{"Valid External Comment?"}
    FLT -- "Yes" --> DM["Private DM + Public Reply + Like"] --> CTX["Sync Post & Comment Context to Buffer + AI Memory"]
```

---

## 4. دور كل AI Agent
1. **`AI Agent` للموقع (`deepseek/deepseek-v4.1-flash`):**
   - يرحب بالعميل بأسلوب مصري دافئ بعد حفظ الطلب من السلة، يوضح تفاصيل الباقات وقواعد تبديل البروتين حسب الفئة، ويستقبل صور إيصالات الدفع.
2. **`Social Media Agent` (`deepseek/deepseek-v4.1-flash`):**
   - موظف مبيعات وخدمة عملاء متكامل على واتساب وماسنجر وإنستجرام؛ يبحث في المنيو (`Search Menu & Packages`)، يجمع بيانات الطلب ويسجله (`Create Social Order`)، يربط إيصالات التحويل (`Attach Social Order Receipt`)، ويصعّد الحالات الخاصة لمختص التغذية أو الفريق عبر تيليجرام (`Notify Customer Service Telegram`).
3. **`Transcribe via OpenRouter` (`google/gemini-2.5-flash`):**
   - يحوّل الرسائل الصوتية بالعامية المصرية أو الإنجليزية إلى نص دقيق يقرأه وكيل السوشيال مباشرة.

---

## الملفات والإعداد (Files & Setup)
- [`dual-ai-agent.sanitized.json`](./dual-ai-agent.sanitized.json) — فلو وكيل الموقع + وكيل السوشيال (`36` Node).
- [`comment-to-dm.sanitized.json`](./comment-to-dm.sanitized.json) — فلو Comment-to-DM ومزامنة الذاكرة (`13` Node).

**المتطلبات قبل التشغيل:** استبدال معرّفات `Postgres`، `OpenRouter`، `Zernio`، `Telegram`، أرقام التواصل والدفع، ومعرّفات الحسابات.
