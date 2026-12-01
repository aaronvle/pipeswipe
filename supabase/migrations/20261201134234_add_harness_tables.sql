-- Agent harness traces. Service role writes bypass row level security.
-- anon and authenticated have no privileges on these tables.

create table public.prompt_versions (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  version text not null,
  content text,
  content_hash text,
  created_at timestamptz not null default now(),
  constraint prompt_versions_name_version_key unique (name, version),
  constraint prompt_versions_content_or_hash check (
    nullif(
      btrim(content, E' \t\n\r\f\v' || chr(160) || chr(8239) || chr(12288) || chr(8203)),
      ''
    ) is not null
    or nullif(
      btrim(content_hash, E' \t\n\r\f\v' || chr(160) || chr(8239) || chr(12288) || chr(8203)),
      ''
    ) is not null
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
  cost_usd numeric,
  constraint runs_tokens_nonnegative check (tokens is null or tokens >= 0),
  -- numeric NaN and Infinity compare as greater than every finite value.
  constraint runs_cost_nonnegative check (
    cost_usd is null or (
      cost_usd >= 0
      and cost_usd <> 'NaN'::numeric
      and cost_usd <> 'Infinity'::numeric
    )
  )
);

create table public.steps (
  id uuid primary key default gen_random_uuid(),
  run_id uuid not null references public.runs (id) on delete cascade,
  -- NO ACTION. The composite key keeps a parent in the same run.
  -- Cascading this foreign key as well as run_id can delete one child twice.
  parent_step_id uuid,
  kind text not null,
  input_json jsonb,
  output_json jsonb,
  latency_ms integer,
  tokens integer,
  cost_usd numeric,
  error text,
  constraint steps_kind_check check (
    kind in ('retrieval', 'filter', 'llm_call', 'tool_call', 'reflect')
  ),
  constraint steps_tokens_nonnegative check (tokens is null or tokens >= 0),
  constraint steps_latency_nonnegative check (latency_ms is null or latency_ms >= 0),
  -- numeric NaN and Infinity compare as greater than every finite value.
  constraint steps_cost_nonnegative check (
    cost_usd is null or (
      cost_usd >= 0
      and cost_usd <> 'NaN'::numeric
      and cost_usd <> 'Infinity'::numeric
    )
  ),
  constraint steps_id_run_id_key unique (id, run_id),
  constraint steps_parent_step_id_fkey foreign key (parent_step_id, run_id)
    references public.steps (id, run_id) on delete no action
);

-- Postgres does not index foreign key columns. These cover joins and deletes.
create index runs_prompt_version_id_idx on public.runs (prompt_version_id);
create index steps_run_id_idx on public.steps (run_id);
create index steps_parent_step_id_idx on public.steps (parent_step_id);

alter table public.prompt_versions enable row level security;
alter table public.runs enable row level security;
alter table public.steps enable row level security;

-- Revoke the client roles only. No privileges are granted back.
revoke all on table public.prompt_versions from anon, authenticated;
revoke all on table public.runs from anon, authenticated;
revoke all on table public.steps from anon, authenticated;
