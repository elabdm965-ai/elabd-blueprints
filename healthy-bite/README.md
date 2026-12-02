# Healthy Bite — Dual AI Ordering, Social Inbox & Comment-to-DM System

Production **n8n + AI Agents + Postgres/Supabase + Zernio** automation suite powering **[Healthy Bite](https://healthy-bite.pages.dev)** — a live healthy meal-ordering and subscription platform.

> **Live App:** [healthy-bite.pages.dev](https://healthy-bite.pages.dev)

---

## Workflows Included

### 1. [`dual-ai-agent.sanitized.json`](./dual-ai-agent.sanitized.json) — Dual Website & Social AI Agent (`24` nodes)
- **Website Order & Chat Flow (`Webhook`):**
  - Persists website orders (`Save Website Order`) into Postgres (`customers`, `orders`, `order_items`) with automatic Telegram failure alerts.
  - Passes context to the Website **AI Agent** (`deepseek/deepseek-v4.1-flash` + Postgres Chat Memory) to confirm orders, explain meal/subscription rules, and handle payment receipts.
- **Omnichannel Social Media Agent (`Social Webhook`):**
  - Supports **WhatsApp, Messenger, and Instagram** via Zernio.
  - **Voice Message Transcription:** Downloads incoming voice notes and transcribes Egyptian Arabic / English audio via OpenRouter (`google/gemini-2.5-flash`).
  - **Human Handover & Pause Control:** Detects `#` / `##` operator commands or WhatsApp Business App replies, pauses AI for 30 minutes, and injects `[خدمة العملاء]` human messages into AI context seamlessly.
  - **8-Second Debounce Buffer (`social_chat_buffer`):** Batches rapid consecutive customer messages into one coherent AI reply.
  - **AI Tools:** `Search Menu & Packages`, `Create Social Order`, `Attach Social Order Receipt`, `Notify Customer Service Telegram`.

### 2. [`comment-to-dm.sanitized.json`](./comment-to-dm.sanitized.json) — Comment-to-DM & AI Memory Sync (`12` nodes)
- Listens to `comment.received` events (`Zernio Comment Webhook`) and filters out own-account/duplicate comments.
- Sends a private DM offer (`Send Private Reply DM`), replies publicly (`Reply Public Comment`), and likes the comment (`Like Comment`).
- Fetches post summary & conversation ID (`Fetch Post Context` + `Find DM Conversation`) and writes the full context into `social_chat_buffer` and `social_chat_histories` so the Social Media Agent remembers what the customer commented on when they reply in DM.

---

## Required Setup

Replace all `YOUR_*` placeholders before activating:

- `YOUR_POSTGRES_CREDENTIAL_ID` — PostgreSQL / Supabase connection
- `YOUR_OPENROUTER_CREDENTIAL_ID` — OpenRouter API key
- `YOUR_ZERNIO_CREDENTIAL_ID` — Zernio (`lateApi`) credential
- `YOUR_TELEGRAM_CREDENTIAL_ID` & `PUT_YOUR_TELEGRAM_CHAT_ID` — Telegram bot & alert chat
- `YOUR_SUPPORT_PHONE`, `YOUR_VODAFONE_CASH_NUMBER`, `YOUR_INSTAPAY_LINK` — Support & payment details
- `YOUR_PROJECT_REF.supabase.co`, `YOUR_APP_DOMAIN` — Storage & notification endpoints
- `YOUR_ACCOUNT_ID_*`, `YOUR_PAGE_ID_*` — Connected social account/page IDs
