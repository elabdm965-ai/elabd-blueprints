# 02. AI Invoice & Financial Document Processor

## 1. المشكلة التجارية التي يحلها (Business Problem)
الفرق المالية والمحاسبية في الشركات تستقبل عشرات الإيميلات يومياً تحتوي على فواتير PDF، صور إيصالات، إشعارات خصم/إضافة، بجانب رسائل عادية وتواقيع بريد إلكتروني مليئة بالصور الدعائية. المعالجة اليدوية تسبب:
- إهدار وقت المحاسبين في فرز الإيميلات غير المالية.
- أخطاء إدخال البيانات في قاعدة البيانات أو تكرار تسجيل نفس الفاتورة عند إعادة الإرسال.
- تأخر اكتشاف الفواتير ذات المبالغ الكبيرة أو المستندات الناقصة التي تحتاج مراجعة عاجلة.

**الحل:** خط معالجة ذكي يفرز المرفقات والنصوص تلقائياً، يستخرج البيانات المحاسبية بدقة عبر **Claude Sonnet 4.6** متعدد الوسائط، يخزّنها في Postgres/Supabase دون تكرار (`Idempotent Upsert`)، ويرسل تنبيهات فورية على تيليجرام للحالات العاجلة أو الأخطاء.

---

## 2. رحلة العمل من البداية للنهاية (End-to-End Workflow)
1. **استخراج المرفقات وتصفيتها (`Extract Email & Filter Attachments`):**
   - يفحص المرفقات ويقبل فقط ملفات `PDF` والصور (`> 10 KB` لاستبعاد شعارات التواقيع).
   - إذا لم توجد مرفقات صالحة، ينتقل لمسار النص (`Filter Financial Email Text`) ويفحص الكلمات المفتاحية المالية قبل استدعاء الذكاء الاصطناعي لتوفير التكلفة.
2. **الاستخراج والتحليل (`Parse Attachment via Claude` / `Parse Email Text via Claude`):**
   - يرسل الملف أو النص المنقّح إلى Claude لاستخراج JSON منظم يشمل: نوع المستند، الاتجاه (`payable` مقابل `receivable`)، اسم المورد، رقم الفاتورة، التاريخ، الإجمالي، الضريبة، والعملة.
3. **التوحيد وحساب الأولوية (`Parse & Normalize Invoice`):**
   - ينظف الأرقام ويحافظ على قيم `null` الحقيقية بدون تخمين، ويحدد مستوى الأولوية (`urgent`, `normal`, `low`).
4. **الحفظ والتنبيه (`Insert Invoice in Postgres` → `Route by Priority Tier`):**
   - يستبعد المستندات غير المالية (`Is Financial Document?`).
   - يحفظ الفاتورة في `public.invoices` مع منع التكرار عبر `ON CONFLICT (message_id, attachment_name)`.
   - يرسل تنبيهاً فورياً على تيليجرام إذا كانت الفاتورة عاجلة (`> 20,000` أو `needs_review = true`) أو عند حدوث أي خطأ تقني.

---

## 3. Architecture Diagram

```mermaid
flowchart LR
    A["Incoming Email"] --> B["Extract & Filter Attachments (>10KB)"]
    B --> C{"Has Valid Attachment?"}
    C -- "Yes" --> D["Claude Sonnet 4.6 (Multimodal PDF/Image)"]
    C -- "No" --> E["Filter Financial Keywords"] --> F{"Likely Financial?"}
    F -- "Yes" --> G["Claude Sonnet 4.6 (Email Text)"]
    D --> H["Parse & Normalize + Priority Tier"]
    G --> H
    H --> I{"Is Financial Document?"}
    I -- "Yes" --> J["Postgres Upsert (public.invoices)"]
    J --> K{"Priority Tier?"}
    K -- "urgent" --> L["Telegram Urgent Alert"]
    D -. "Error" .-> ERR["Telegram Error Alert"]
    G -. "Error" .-> ERR
    J -. "Error" .-> ERR
```

---

## 4. دور كل AI Agent / LLM Node
- **`Parse Attachment via Claude` & `Parse Email Text via Claude` (نموذج `anthropic/claude-sonnet-4.6`):**
  - **الدور:** محلل مستندات مالية متعدد الوسائط (Multimodal Financial Extractor).
  - **المهام:**
    - تصنيف المستند بدقة (`invoice`, `credit_note`, `debit_note`, `statement_of_account`, `receipt`, `quotation`, `not_financial`).
    - تحديد اتجاه الفاتورة (`payable` أم `receivable`) بناءً على موقع اسم الشركة (`companyName`) داخل المستند.
    - الالتزام الصارم بعدم تخمين أي رقم أو حقل غير واضح وإرجاع `null` مع تفعيل `needs_review = true` وتوضيح السبب.

---

## الملفات والإعداد (Files & Setup)
- [`workflow.sanitized.json`](./workflow.sanitized.json) — ملف الـ Workflow المنضف (`12` Node).
- [`schema.sql`](./schema.sql) — سيكوال إنشاء جدول `public.invoices` والقيود والفهارس بدون أي بيانات.

**المتطلبات قبل التشغيل:** تنفيذ [`schema.sql`](./schema.sql) في Supabase، ثم استبدال `YOUR_COMPANY_NAME` ومعرّفات `OpenRouter` و`Postgres` و`Telegram`.
