# Elabd Blueprints — AI Automation & Vibe-Coded Systems

Sanitized **n8n** workflows, AI agents, and **vibe-coded full-stack systems** (Supabase, APIs, webhooks & custom web apps) built by **[Mohamed Elabd](https://mohamed-elabd-portfolio.pages.dev/)**.

> **Security Note:** All exports and codebases in this repository are sanitized. Real API keys, webhook UUIDs, credential IDs, and private Supabase/n8n instance URLs have been replaced with safe placeholders (`YOUR_*`).

---

## Systems Index

| # | System | Type | Stack | Folder |
| :- | :--- | :--- | :--- | :--- |
| 01 | **Shobbak — AI Event Ticketing & Check-In** | n8n + AI Agent | n8n, OpenRouter (Claude), Supabase, Gmail, HTML/QR | [`shobbak-ticketing/`](./shobbak-ticketing) |
| 02 | **AI Invoice & Financial Document Processor** | n8n + Multimodal AI | n8n, Claude Sonnet (OpenRouter), Postgres/Supabase, Telegram | [`ai-invoice-processor/`](./ai-invoice-processor) |
| 03 | **Social Media Content Factory** | n8n + 6 AI Agents | n8n, Claude Sonnet, Gemini, Zernio API, Google Sheets | [`social-media-content-factory/`](./social-media-content-factory) |
| 04 | **Healthy Bite — Dual AI Ordering & Comment-to-DM** | n8n + Vibe-Coded App | n8n, DeepSeek, Gemini Audio, Postgres/Supabase, Zernio, Telegram | [`healthy-bite/`](./healthy-bite) |
| 05 | **Restaurant Reservation & Review System** | n8n + PL/pgSQL RPC | n8n, OpenRouter, Supabase RPC, Twilio WhatsApp, Google Sheets, Telegram | [`restaurant-reservations/`](./restaurant-reservations) |

---

## How to Import Any n8n Workflow

1. Download the `workflow.sanitized.json` file from the project folder.
2. In **n8n**, go to **Workflows → Import from File**.
3. Replace all `YOUR_*` placeholders (Supabase URL, n8n domain, credential IDs) with your own credentials and endpoints.
4. Activate the workflow.
