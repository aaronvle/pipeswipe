-- Agent harness traces. Service role writes bypass row level security.
-- anon and authenticated have no policies, so both are denied.

create table public.prompt_versions (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  version text not null,
  content text,
  content_hash text,
  created_at timestamptz not null default now(),
  constraint prompt_versions_name_version_key unique (name, version),
  constraint prompt_versions_content_or_hash check (
    content is not null or content_hash is not null
  )
);

create table public.runs (
  id uuid primary key default gen_random_uuid(),
  -- Plain uuid. The reps table arrives in a separate change, which adds this foreign key.
  -- Index rep_id in that change.
  rep_id uuid not null,
  trigger text not null,
  status text not null,
  model text,
  prompt_version_id uuid not null references public.prompt_versions (id) on delete restrict,
  dataset_version text,
  started_at timestamptz,
  finished_at timestamptz,
  tokens integer,
  cost_usd numeric
);

create table public.steps (
  id uuid primary key default gen_random_uuid(),
  run_id uuid not null references public.runs (id) on delete cascade,
  -- NO ACTION so a run delete does not cascade through the parent pointer as well.
  parent_step_id uuid references public.steps (id) on delete no action,
  kind text not null,
  input_json jsonb,
  output_json jsonb,
  latency_ms integer,
  tokens integer,
  cost_usd numeric,
  error text,
  constraint steps_kind_check check (
    kind in ('retrieval', 'filter', 'llm_call', 'tool_call', 'reflect')
  )
);

-- Postgres does not index foreign key columns. These cover joins and deletes.
create index runs_prompt_version_id_idx on public.runs (prompt_version_id);
create index steps_run_id_idx on public.steps (run_id);
create index steps_parent_step_id_idx on public.steps (parent_step_id);

alter table public.prompt_versions enable row level security;
alter table public.runs enable row level security;
alter table public.steps enable row level security;
