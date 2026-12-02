# Shobbak — AI Event Ticketing & Check-In System

An automated end-to-end event ticketing and attendee management system built with **n8n**, **Supabase**, **OpenRouter (Claude)**, and **Gmail**.

---

## Architecture & Capabilities

This workflow (`36` nodes) powers 4 connected flows:

1. **Web Form Registration (`On form submission`)**
   - Custom-styled Arabic/English registration form with deadline cutoff (`If`).
   - Registers attendee via Supabase RPC (`register_attendee`) and enforces duplicate/capacity checks (`If1`).
   - Generates a gender-themed HTML ticket with a dynamic QR code and sends it via Gmail.
2. **Conversational AI Booking Agent (`Webhook` → `AI Agent`)**
   - Uses `anthropic/claude-sonnet-4.5` via OpenRouter + `Simple Memory` (`contextWindowLength: 10`).
   - Hardened system prompt against prompt injection and out-of-scope requests.
   - Collects attendee details in Egyptian Arabic, books tickets (`register_attendee1`), looks up reservations by Unique Code (`Get a row in Supabase`), and cancels bookings (`Delete`).
3. **Booking Cancellation Flow (`delete` Webhook)**
   - Deletes the attendee record from Supabase by `Unique Code` and sends a cancellation confirmation email via Gmail.
4. **Gate Check-In Verification (`Webhook2`)**
   - Verifies attendee `Unique Code` against Supabase and returns attendee identity details for gate check-in.

---

## Files

- [`workflow.sanitized.json`](./workflow.sanitized.json) — Sanitized n8n workflow export ready for import.

---

## Required Setup Before Activating

Replace the following placeholders after importing into n8n:

- `YOUR_PROJECT_REF.supabase.co` → Your Supabase project URL
- `YOUR_N8N_DOMAIN` → Your n8n instance domain (for internal webhook tool calls)
- `YOUR_SUPABASE_CREDENTIAL_ID` → Your n8n Supabase credential
- `YOUR_GMAIL_CREDENTIAL_ID` → Your n8n Gmail OAuth2 credential
- `YOUR_OPENROUTER_CREDENTIAL_ID` → Your n8n OpenRouter API credential
