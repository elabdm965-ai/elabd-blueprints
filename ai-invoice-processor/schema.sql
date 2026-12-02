-- Supabase / PostgreSQL Schema for AI Invoice & Financial Document Processor
-- Schema only (no seed data)

CREATE TABLE IF NOT EXISTS public.invoices (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  message_id text NOT NULL,
  attachment_name text NOT NULL DEFAULT '',
  from_email text,
  subject text,
  received_at timestamptz,
  processed_at timestamptz NOT NULL DEFAULT now(),
  is_financial_document boolean NOT NULL DEFAULT false,
  document_type text,
  direction text,
  vendor_name text,
  invoice_number text,
  invoice_date date,
  total_amount numeric(14, 2),
  tax_amount numeric(14, 2),
  currency text,
  needs_review boolean NOT NULL DEFAULT false,
  review_reason text,
  priority_tier text NOT NULL DEFAULT 'low',
  CONSTRAINT invoices_message_attachment_unique UNIQUE (message_id, attachment_name)
);

CREATE INDEX IF NOT EXISTS idx_invoices_priority_review
  ON public.invoices (priority_tier, needs_review);

CREATE INDEX IF NOT EXISTS idx_invoices_received_at
  ON public.invoices (received_at DESC);

ALTER TABLE public.invoices ENABLE ROW LEVEL SECURITY;
