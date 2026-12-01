-- CRM tables for synthetic sales data.
-- Client roles get no policies and no grants. service_role keeps the
-- platform default, which bypasses RLS and stays server-side.
-- updated_at is maintained by the bundled moddatetime trigger in extensions.

create extension if not exists moddatetime with schema extensions;

create table public.reps (
  id uuid primary key default gen_random_uuid(),
  source text not null,
  source_id text not null,
  name text,
  email text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (source, source_id),
  constraint reps_source_not_blank check (btrim(source) <> '' and btrim(source_id) <> '')
);

create trigger reps_set_updated_at
before update on public.reps
for each row
execute function extensions.moddatetime(updated_at);

create table public.accounts (
  id uuid primary key default gen_random_uuid(),
  source text not null,
  source_id text not null,
  name text not null,
  segment text,
  industry text,
  region text,
  size_band text,
  account_score numeric,
  owner_rep_id uuid references public.reps (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (source, source_id),
  constraint accounts_source_not_blank check (btrim(source) <> '' and btrim(source_id) <> '')
);

create index accounts_owner_rep_id_idx on public.accounts (owner_rep_id);

create trigger accounts_set_updated_at
before update on public.accounts
for each row
execute function extensions.moddatetime(updated_at);

create table public.contacts (
  id uuid primary key default gen_random_uuid(),
  source text not null,
  source_id text not null,
  account_id uuid not null references public.accounts (id) on delete restrict,
  name text,
  email text,
  role text,
  seniority text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (source, source_id),
  constraint contacts_source_not_blank check (btrim(source) <> '' and btrim(source_id) <> '')
);

create index contacts_account_id_idx on public.contacts (account_id);

create trigger contacts_set_updated_at
before update on public.contacts
for each row
execute function extensions.moddatetime(updated_at);

create table public.leads (
  id uuid primary key default gen_random_uuid(),
  source text not null,
  source_id text not null,
  account_id uuid references public.accounts (id) on delete set null,
  contact_id uuid references public.contacts (id) on delete set null,
  owner_rep_id uuid references public.reps (id) on delete set null,
  status text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (source, source_id),
  constraint leads_source_not_blank check (btrim(source) <> '' and btrim(source_id) <> '')
);

create index leads_account_id_idx on public.leads (account_id);
create index leads_contact_id_idx on public.leads (contact_id);
create index leads_owner_rep_id_idx on public.leads (owner_rep_id);

create trigger leads_set_updated_at
before update on public.leads
for each row
execute function extensions.moddatetime(updated_at);

create table public.deals (
  id uuid primary key default gen_random_uuid(),
  source text not null,
  source_id text not null,
  account_id uuid not null references public.accounts (id) on delete restrict,
  lead_id uuid references public.leads (id) on delete set null,
  contact_id uuid references public.contacts (id) on delete set null,
  owner_rep_id uuid references public.reps (id) on delete set null,
  name text,
  stage text,
  amount numeric,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (source, source_id),
  constraint deals_source_not_blank check (btrim(source) <> '' and btrim(source_id) <> ''),
  constraint deals_amount_nonnegative check (amount >= 0)
);

create index deals_account_id_idx on public.deals (account_id);
create index deals_lead_id_idx on public.deals (lead_id);
create index deals_contact_id_idx on public.deals (contact_id);
create index deals_owner_rep_id_idx on public.deals (owner_rep_id);

create trigger deals_set_updated_at
before update on public.deals
for each row
execute function extensions.moddatetime(updated_at);

create table public.activities (
  id uuid primary key default gen_random_uuid(),
  source text not null,
  source_id text not null,
  rep_id uuid references public.reps (id) on delete set null,
  account_id uuid references public.accounts (id) on delete restrict,
  contact_id uuid references public.contacts (id) on delete restrict,
  lead_id uuid references public.leads (id) on delete restrict,
  deal_id uuid references public.deals (id) on delete restrict,
  activity_type text,
  outcome text,
  occurred_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (source, source_id),
  constraint activities_source_not_blank check (btrim(source) <> '' and btrim(source_id) <> '')
);

create index activities_rep_id_idx on public.activities (rep_id);
create index activities_account_id_idx on public.activities (account_id);
create index activities_contact_id_idx on public.activities (contact_id);
create index activities_lead_id_idx on public.activities (lead_id);
create index activities_deal_id_idx on public.activities (deal_id);

create trigger activities_set_updated_at
before update on public.activities
for each row
execute function extensions.moddatetime(updated_at);

create table public.signals (
  id uuid primary key default gen_random_uuid(),
  source text not null,
  source_id text not null,
  account_id uuid references public.accounts (id) on delete set null,
  contact_id uuid references public.contacts (id) on delete set null,
  lead_id uuid references public.leads (id) on delete set null,
  signal_type text not null,
  properties jsonb not null default '{}'::jsonb,
  occurred_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (source, source_id),
  constraint signals_source_not_blank check (btrim(source) <> '' and btrim(source_id) <> ''),
  constraint signals_signal_type_check check (
    signal_type in ('touch', 'session', 'page_view')
  )
);

create index signals_account_id_idx on public.signals (account_id);
create index signals_contact_id_idx on public.signals (contact_id);
create index signals_lead_id_idx on public.signals (lead_id);

create trigger signals_set_updated_at
before update on public.signals
for each row
execute function extensions.moddatetime(updated_at);

alter table public.reps enable row level security;
alter table public.accounts enable row level security;
alter table public.contacts enable row level security;
alter table public.leads enable row level security;
alter table public.deals enable row level security;
alter table public.activities enable row level security;
alter table public.signals enable row level security;

-- This local config still auto-exposes new public tables, and truncate is not
-- covered by RLS. Revoke the client roles only. No privileges are granted back.
revoke all on table public.reps from anon, authenticated;
revoke all on table public.accounts from anon, authenticated;
revoke all on table public.contacts from anon, authenticated;
revoke all on table public.leads from anon, authenticated;
revoke all on table public.deals from anon, authenticated;
revoke all on table public.activities from anon, authenticated;
revoke all on table public.signals from anon, authenticated;
