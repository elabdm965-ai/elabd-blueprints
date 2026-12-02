# Social Media Content Factory — Multi-Platform AI Publisher & Auto-Responder

An end-to-end **n8n + Claude Sonnet + Gemini + Zernio + Google Sheets** automation system that ingests media (images/videos) and workflow context, generates platform-tailored posts across **6 social networks**, logs published metadata to Google Sheets, and automatically replies to incoming comments and DMs with post-aware context.

---

## Architecture & Flows

1. **Media Ingestion & Presigned Upload (`Webhook` / `Webhook1`)**
   - Separates image/video binaries from accompanying workflow/brief text files (`Extract from File`).
   - Requests presigned upload URLs from Zernio (`/api/v1/media/presign`), uploads media via `PUT`, collects `publicUrls`, and dispatches per-platform jobs.
2. **Multi-Platform AI Publishing Agents (`Webhook2` → `Switch`)**
   - Normalizes Arabic & English platform names (`Code in JavaScript10`) and routes to dedicated **Claude Sonnet 4.6** agents for:
     - **TikTok** (photo carousel & video posts)
     - **YouTube** (video title, description, tags)
     - **Instagram** (feed images & Reels)
     - **Twitter / X** (concise 280-char posts + media)
     - **Facebook** (feed images & Reels)
     - **LinkedIn** (professional posts with links placed in `firstComment` to protect reach)
   - Logs `{ postId, platform, status, summary, timestamp }` into Google Sheets.
3. **Context-Aware Comment & DM Auto-Responder (`Webhook3` → `AI Agent`)**
   - Listens to `message.received` and `comment.received` webhook events.
   - Ignores own-account comments (`If1`), fetches the original post `summary` from Google Sheets by `postId`, and replies in natural Egyptian Arabic / English using `Simple Memory` per conversation.

---

## Files

- [`workflow.sanitized.json`](./workflow.sanitized.json) — Sanitized n8n workflow export ready for import.

---

## Required Setup

Replace all `YOUR_*` placeholders after importing into n8n:

- `YOUR_N8N_DOMAIN` → Your n8n instance domain
- `YOUR_ZERNIO_CREDENTIAL_ID` → Your Zernio (`lateApi`) credential in n8n
- `YOUR_OPENROUTER_CREDENTIAL_ID` → Your OpenRouter API credential in n8n
- `YOUR_GOOGLE_SHEETS_CREDENTIAL_ID` → Your Google Sheets OAuth2 credential in n8n
- `YOUR_GOOGLE_SHEET_ID` → Target Google Sheet ID with columns: `postId`, `platform`, `status`, `summary`, `timestamp`
- `YOUR_*_ACCOUNT_ID` → Your connected Zernio account IDs for TikTok, YouTube, Instagram, Twitter/X, Facebook, and LinkedIn
