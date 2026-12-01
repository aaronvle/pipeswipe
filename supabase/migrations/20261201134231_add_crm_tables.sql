-- CRM tables for synthetic sales data.
-- Client roles get no policies and no grants. service_role keeps the
-- platform default, which bypasses RLS and stays server-side.

create table public.reps (
  id uuid primary key default gen_random_uuid(),
  source text not null,
  source_id text not null,
  name text not null,
  email text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (source, source_id),
  constraint reps_source_not_blank check (source <> '' and source_id <> '')
);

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
  constraint accounts_source_not_blank check (source <> '' and source_id <> '')
);

create index accounts_owner_rep_id_idx on public.accounts (owner_rep_id);

create table public.contacts (
  id uuid primary key default gen_random_uuid(),
  source text not null,
  source_id text not null,
  account_id uuid not null references public.accounts (id) on delete restrict,
  name text not null,
  email text,
  role text,
  seniority text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (source, source_id),
  constraint contacts_source_not_blank check (source <> '' and source_id <> '')
);

create index contacts_account_id_idx on public.contacts (account_id);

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
  constraint leads_source_not_blank check (source <> '' and source_id <> '')
);

create index leads_account_id_idx on public.leads (account_id);
create index leads_contact_id_idx on public.leads (contact_id);
create index leads_owner_rep_id_idx on public.leads (owner_rep_id);

create table public.deals (
  id uuid primary key default gen_random_uuid(),
  source text not null,
  source_id text not null,
  account_id uuid not null references public.accounts (id) on delete restrict,
  contact_id uuid references public.contacts (id) on delete set null,
  owner_rep_id uuid references public.reps (id) on delete set null,
  name text not null,
  stage text,
  amount numeric,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (source, source_id),
  constraint deals_source_not_blank check (source <> '' and source_id <> '')
);

create index deals_account_id_idx on public.deals (account_id);
create index deals_contact_id_idx on public.deals (contact_id);
create index deals_owner_rep_id_idx on public.deals (owner_rep_id);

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
  occurred_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (source, source_id),
  constraint activities_source_not_blank check (source <> '' and source_id <> '')
);

create index activities_rep_id_idx on public.activities (rep_id);
create index activities_account_id_idx on public.activities (account_id);
create index activities_contact_id_idx on public.activities (contact_id);
create index activities_lead_id_idx on public.activities (lead_id);
create index activities_deal_id_idx on public.activities (deal_id);

create table public.signals (
  id uuid primary key default gen_random_uuid(),
  source text not null,
  source_id text not null,
  account_id uuid not null references public.accounts (id) on delete restrict,
  contact_id uuid references public.contacts (id) on delete set null,
  touches integer not null default 0,
  sessions integer not null default 0,
  page_views integer not null default 0,
  occurred_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (source, source_id),
  constraint signals_source_not_blank check (source <> '' and source_id <> ''),
  constraint signals_counts_nonnegative check (
    touches >= 0
    and sessions >= 0
    and page_views >= 0
  )
);

create index signals_account_id_idx on public.signals (account_id);
create index signals_contact_id_idx on public.signals (contact_id);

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
