# Restaurant Reservation & Review System

A concurrency-safe **n8n + PostgreSQL/Supabase + Twilio WhatsApp + Google Sheets + Telegram** restaurant booking and automated post-visit review system.

---

## Architecture & Key Features

1. **WhatsApp AI Reservation Agent (`Webhook` → `AI Agent` → `HTTP Request` via Twilio)**
   - Collects booking details conversationally in Arabic/English (name, group type, party size, date, time, occasion, duration, table count) with automatic WhatsApp phone detection.
   - Calls Supabase RPC `rz_process_reservation_x92` to validate and persist bookings, returning instant confirmation or alternative free time-slot ranges.
2. **Concurrency-Safe Database Logic (`schema.sql`)**
   - Uses `pg_advisory_xact_lock(hashtext(p_date::text))` per booking date to eliminate race conditions and double-booking.
   - Enforces Egyptian phone regex (`+20\d{10}`), table capacity (`5` guests/table), operating hours (`2 PM – 2 AM`), and computes contiguous 30-minute free time-slot suggestions when a requested slot is full.
3. **Web Form Fallback (`فورم المطعم`)**
   - Custom dark-gold styled n8n Form Trigger with JavaScript normalization (`صياغة البياانات`) feeding the same Supabase RPC + instant Telegram admin alerts (`تنبيهات الاداره1`).
4. **Daily Cleanup, Archiving & Review Requests (`Schedule Trigger`)**
   - Runs daily at 8:00 AM, deletes past reservations from Postgres, archives them to Google Sheets, triggers personalized post-visit WhatsApp review messages, and forwards customer ratings to the team on Telegram.

---

## Files

- [`schema.sql`](./schema.sql) — Idempotent Postgres/Supabase table (`kx_reservations_q47`) and PL/pgSQL functions (`format_time_arabic_x92`, `rz_process_reservation_x92`).
- [`workflow.sanitized.json`](./workflow.sanitized.json) — Sanitized n8n workflow export (`18` nodes).

---

## Required Setup

1. Run [`schema.sql`](./schema.sql) in your Supabase SQL Editor.
2. Import [`workflow.sanitized.json`](./workflow.sanitized.json) into n8n.
3. Replace all `YOUR_*` placeholders:
   - `YOUR_PROJECT_REF.supabase.co` & `YOUR_SUPABASE_CREDENTIAL_ID`
   - `YOUR_TWILIO_ACCOUNT_SID`, `YOUR_TWILIO_WHATSAPP_NUMBER`, `YOUR_TWILIO_AUTH_CREDENTIAL_ID`
   - `YOUR_N8N_DOMAIN`, `YOUR_OPENROUTER_CREDENTIAL_ID`, `YOUR_POSTGRES_CREDENTIAL_ID`
   - `YOUR_TELEGRAM_CREDENTIAL_ID`, `YOUR_TELEGRAM_CHAT_ID`
   - `YOUR_GOOGLE_SHEET_ID`, `YOUR_GOOGLE_SHEETS_CREDENTIAL_ID`
