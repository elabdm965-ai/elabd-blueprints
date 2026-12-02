# AI Invoice & Financial Document Processor

An automated **n8n + Claude + Supabase/Postgres + Telegram** pipeline that reads incoming emails, filters out non-financial noise and signature logos, extracts structured accounting data from PDFs, images, or email text, upserts records into Postgres, and routes urgent or incomplete invoices to Telegram.

---

## Architecture & Flow

1. **Email & Attachment Filtering (`Extract Email & Filter Attachments`)**
   - Accepts PDFs and images (`png`, `jpg`, `webp`) while skipping small signature logos (`< 10 KB`).
   - Falls back to email body text when no valid attachment is present, pre-filtering with financial keywords (`Filter Financial Email Text`) to avoid unnecessary LLM calls.
2. **Multimodal AI Extraction (`Parse Attachment via Claude` / `Parse Email Text via Claude`)**
   - Uses `anthropic/claude-sonnet-4.6` via OpenRouter to classify financial documents (`invoice`, `credit_note`, `debit_note`, `statement_of_account`, `receipt`, `quotation`) and determine `payable` vs. `receivable` relative to `companyName`.
   - Enforces strict `null` preservation without guessing unclear values and flags `needs_review = true` when critical fields are missing.
3. **Normalization & Priority Routing (`Parse & Normalize Invoice` → `Route by Priority Tier`)**
   - Assigns `priority_tier`:
     - `urgent`: `needs_review = true` or `total_amount > 20,000`
     - `normal`: `total_amount >= 5,000`
     - `low`: all other valid financial documents
4. **Idempotent Postgres Upsert & Error Alerts (`Insert Invoice in Postgres`)**
   - Upserts into `public.invoices` with `ON CONFLICT (message_id, attachment_name) DO UPDATE` so multi-attachment emails and retries never create duplicates.
   - Sends Telegram alerts for `urgent` invoices and processing errors.

---

## Files

- [`workflow.sanitized.json`](./workflow.sanitized.json) — Sanitized n8n workflow export ready for import.
- [`schema.sql`](./schema.sql) — Clean Postgres/Supabase DDL (`public.invoices` table, unique constraint, indexes, and RLS).

---

## Setup

1. Run [`schema.sql`](./schema.sql) in your Supabase SQL Editor or PostgreSQL database.
2. Import [`workflow.sanitized.json`](./workflow.sanitized.json) into n8n.
3. Connect an email trigger (IMAP / Gmail Trigger) into **`Extract Email & Filter Attachments`**.
4. In **`Extract Email & Filter Attachments`**, replace `YOUR_COMPANY_NAME` with your company name.
5. Configure your OpenRouter, Postgres, and Telegram credentials + chat IDs.
