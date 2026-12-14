# 04. Healthy Bite — AI Social Agent, Hardened Web Platform & Comment-to-DM System

> **Live Web App:** [healthy-bite.pages.dev](https://healthy-bite.pages.dev)  
> **Web App Repo:** [github.com/elabdm965-ai/healthy-bite](https://github.com/elabdm965-ai/healthy-bite)

## 1. المشكلة التجارية التي يحلها (Business Problem)
مطاعم الوجبات الصحية والاشتراكات اليومية تواجه تحدياً مزدوجاً على الويب والسوشيال ميديا:
- العملاء يتواصلون عبر عدة قنوات (**الموقع الإلكتروني، واتساب، ماسنجر، إنستجرام**) ويرسلون رسائل صوتية متقطعة أو صور إيصالات دفع، أو يسألون عن السعرات وتبديل الوجبات.
- عند تدخل موظف خدمة العملاء البشري في المحادثة لتأكيد مصاريف التوصيل أو التعامل مع حالة خاصة، يفقد البوت السياق أو يقاطع الموظف.
- الواجهة الأمامية للموقع تحتاج سرعة تحميل فائقة على الجوال وحماية حقيقية لمفاتيح قاعدة البيانات ونقاط الإشعارات من إساءة الاستخدام.

**الحل:** منصة متكاملة تجمع بين **تطبيق ويب Angular 20 محمي عبر Cloudflare Pages Functions** و**منظومة n8n ذكية** لقنوات التواصل الاجتماعي، مع تفريغ الصوت، تجميع الرسائل المتلاحقة، تفاعلات الإيموجي، تسليم سلس للبشر، ومعالج أخطاء مركزي.

---

## 2. مكونات المنظومة (System Architecture)

### أ) تطبيق الويب وطبقة الحماية والأداء (`healthy-bite` Web App)
1. **Cloudflare Edge Reverse Proxy (`/api/supabase/[[path]]`):**
   - يخفي عنوان Supabase ومفتاح `anon` بالكامل على السيرفر، ويحقن المفتاح الحقيقي في Cloudflare فقط.
   - يطبّق **Strict Anon Allowlist** على موارد REST المسموحة فقط (`menu_view`, `categories`, `subscription_packages`, `weekly_meal_plan`, `offers`, `rpc/get_site_stats`)، ويعطل التسجيل العام (`auth/v1/signup`).
   - يفحص الـ Origin لطلبات الكتابة (`POST/PATCH/DELETE`) ويطبّق **Edge Rate Limiting**.
2. **نقطة إشعارات تيليجرام المؤمّنة (`/api/notify-telegram`):**
   - محمية بحد أقصى للطلبات (`8 req/60s`)، فحص حجم الحمولة (`16KB`)، ومصادقة timing-safe عبر `x-notify-secret` مع دعم الإرسال لعدة `chat_id` بالتوازي.
3. **أداء الواجهة (Frontend Performance & Security):**
   - إزالة `@supabase/supabase-js` من حزمة المتجر الأولية واستبدالها بطلبات `fetch` مباشرة عبر البروكسي مع استراتيجية **SWR Resilience** وتطبيع الصور (`imageUtils.ts`).
   - ترويسات أمان صارمة (`CSP`, `HSTS`, `X-Frame-Options: DENY`) وكاش `immutable` للأصول في `public/_headers`.

### ب) وكيل السوشيال ميديا في n8n (`social-agent.sanitized.json` — 33 Node)
1. **صندوق الوارد الموحّد (`Social Webhook`):**
   - يتحقق من الرسائل الصادرة من الفريق (`Is Outbound?`): يدعم أوامر الإيقاف `#` والتشغيل `##` وردود WhatsApp Business App لإيقاف الـ AI 30 دقيقة وحفظ رد الموظف.
   - **تفريغ الصوت:** يفرّغ الرسائل الصوتية (`audio`) عبر `google/gemini-2.5-flash` في OpenRouter.
   - **إثراء بيانات العميل (`Get Zernio Conversation` + `Merge Contact Info`):** يجلب بيانات المحادثة وجهات الاتصال من Zernio Inbox API.
   - **Debounce Buffer (8 ثوانٍ):** يجمع الرسائل المتلاحقة للعميل في `social_chat_buffer` قبل تمريرها لـ `Social Media Agent` (`anthropic/claude-haiku-5.5`).
   - **أدوات الوكيل:** البحث في المنيو والباقات (`Search Menu & Packages`)، إنشاء الطلبات (`Create Social Order`)، إرفاق إيصالات الدفع (`Attach Social Order Receipt`)، وتنبيه خدمة العملاء (`Notify Customer Service Telegram`).
   - **التفاعل والرد الذكي:** يدعم إرسال **Emoji Reactions** عبر Zernio (`Send Reaction via Zernio`)، استخراج صور الوجبات (`[IMAGE_URL:...]`)، وإرسال تنبيه فوري عبر `/api/notify-telegram` إذا فشل الـ Agent (`Alert Agent Failure`).

### ج) معالج الأخطاء المركزي (`error-handler.sanitized.json`) & مسار التعليقات (`comment-to-dm.sanitized.json`)
- **`Healthy Bite — Error Handler`:** يلتقط أي خطأ غير متوقع في مسارات Healthy Bite ويرسل تفاصيل الـ Workflow والـ Node ورابط التنفيذ فوراً عبر تيليجرام.
- **`Handle IG & FB Comment to DM`:** يرد على تعليقات إنستجرام وفيسبوك برسالة خاصة + رد عام + إعجاب مع حقن سياق البوست في ذاكرة الوكيل.

---

## 3. Architecture Diagram

```mermaid
flowchart TD
    USR["Customer (Web / WA / IG / FB)"] -->|"Web Storefront"| CF["Cloudflare Pages + Edge Rate Limiter"]
    CF -->|"Strict Allowlist Proxy"| SB["Supabase / Postgres"]
    CF -->|"/api/notify-telegram"| TG["Telegram Team Alerts"]

    USR -->|"Social DM / Voice / Receipt"| ZRN["Zernio Social Webhook"]
    ZRN --> OUT{"Is Outbound?"}
    OUT -- "Yes" --> HND["Pause AI 30m + Log Human Reply"]
    OUT -- "No" --> AUD{"Audio?"}
    AUD -- "Yes" --> TR["Gemini 2.5 Flash Transcription"] --> ENR["Zernio Conversation Enrichment"]
    AUD -- "No" --> ENR
    ENR --> PAU{"AI Paused?"}
    PAU -- "Yes" --> SAV["Save to History Only"]
    PAU -- "No" --> BUF["8s Debounce Buffer"] --> SA["Social Media Agent (Claude Haiku 5.5)"]
    SA --> TOOLS["Tools: Menu / Create Order / Receipt / Telegram API"]
    SA -. "onError" .-> FAIL["POST /api/notify-telegram"]
    SA --> RXP{"Reaction / Image / Text?"}
    RXP -->|"Reaction"| ZRX["Send Reaction via Zernio"]
    RXP -->|"Image"| ZIMG["Send Image + Text via Zernio"]
    RXP -->|"Text"| ZTXT["Send Text via Zernio"]
    ERR["Unhandled Workflow Error"] --> EHD["Error Handler -> Telegram"]
```

---

## 4. الملفات (Files)
- [`social-agent.sanitized.json`](./social-agent.sanitized.json) — فلو وكيل السوشيال ميديا المحدّث (`33` Node).
- [`error-handler.sanitized.json`](./error-handler.sanitized.json) — معالج الأخطاء المركزي (`2` Nodes).
- [`comment-to-dm.sanitized.json`](./comment-to-dm.sanitized.json) — فلو Comment-to-DM ومزامنة الذاكرة (`13` Node).
