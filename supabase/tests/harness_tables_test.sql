BEGIN;
SELECT plan(24);

-- Inserts below run as postgres, the role that bypasses row level security.
SET LOCAL ROLE postgres;
SELECT ok(current_user = 'postgres', 'harness writes in this test run as postgres');

SELECT lives_ok(
  $$
    INSERT INTO public.prompt_versions (name, version, content_hash)
    VALUES ('next-best-action', '2', 'synthetic-hash-2')
  $$,
  'a prompt version can be stored as a hash'
);

SELECT throws_ok(
  $$
    INSERT INTO public.prompt_versions (name, version)
    VALUES ('next-best-action', '3')
  $$,
  '23514',
  'new row for relation "prompt_versions" violates check constraint "prompt_versions_content_or_hash"',
  'a prompt version requires content or a hash'
);

INSERT INTO public.prompt_versions (id, name, version, content)
VALUES (
  '11111111-1111-4111-8111-111111111111',
  'next-best-action',
  '1',
  'synthetic prompt body'
);

SELECT throws_ok(
  $$
    INSERT INTO public.prompt_versions (name, version, content)
    VALUES ('next-best-action', '1', 'duplicate')
  $$,
  '23505',
  'duplicate key value violates unique constraint "prompt_versions_name_version_key"',
  'prompt version name and version are unique together'
);

SELECT results_eq(
  $$
    SELECT id, name, version, content
    FROM public.prompt_versions
    WHERE id = '11111111-1111-4111-8111-111111111111'
  $$,
  $$
    VALUES (
      '11111111-1111-4111-8111-111111111111'::uuid,
      'next-best-action'::text,
      '1'::text,
      'synthetic prompt body'::text
    )
  $$,
  'postgres can read an inserted prompt version'
);

-- rep_id points at no row. The reps foreign key is intentionally absent.
INSERT INTO public.runs (
  id,
  rep_id,
  trigger,
  status,
  model,
  prompt_version_id,
  dataset_version,
  started_at,
  finished_at,
  tokens,
  cost_usd
)
VALUES (
  '22222222-2222-4222-8222-222222222222',
  'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
  'manual',
  'succeeded',
  'synthetic-model',
  '11111111-1111-4111-8111-111111111111',
  'dataset-v1',
  '2026-12-01T12:00:00Z',
  '2026-12-01T12:00:02Z',
  120,
  0.012345
);

SELECT ok(
  NOT EXISTS (
    SELECT 1
    FROM pg_constraint AS c
    JOIN pg_attribute AS a
      ON a.attrelid = c.conrelid
     AND a.attnum = ANY (c.conkey)
    WHERE c.conrelid = 'public.runs'::regclass
      AND c.contype = 'f'
      AND a.attname = 'rep_id'
  ),
  'runs.rep_id has no foreign key'
);

SELECT results_eq(
  $$
    SELECT
      rep_id,
      prompt_version_id,
      trigger,
      status,
      model,
      dataset_version,
      started_at,
      finished_at,
      tokens,
      cost_usd
    FROM public.runs
    WHERE id = '22222222-2222-4222-8222-222222222222'
  $$,
  $$
    VALUES (
      'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'::uuid,
      '11111111-1111-4111-8111-111111111111'::uuid,
      'manual'::text,
      'succeeded'::text,
      'synthetic-model'::text,
      'dataset-v1'::text,
      '2026-12-01T12:00:00Z'::timestamptz,
      '2026-12-01T12:00:02Z'::timestamptz,
      120::integer,
      0.012345::numeric
    )
  $$,
  'postgres can read an inserted run with tokens and cost'
);

INSERT INTO public.steps (
  id,
  run_id,
  parent_step_id,
  kind,
  input_json,
  output_json,
  latency_ms,
  tokens,
  cost_usd,
  error
)
VALUES
  (
    '33333333-3333-4333-8333-333333333333',
    '22222222-2222-4222-8222-222222222222',
    NULL,
    'llm_call',
    '{"prompt":"synthetic"}'::jsonb,
    '{"text":"synthetic answer"}'::jsonb,
    80,
    100,
    0.010000,
    NULL
  ),
  (
    '44444444-4444-4444-8444-444444444444',
    '22222222-2222-4222-8222-222222222222',
    '33333333-3333-4333-8333-333333333333',
    'tool_call',
    '{"tool":"lookup"}'::jsonb,
    '{"rows":1}'::jsonb,
    15,
    20,
    0.002345,
    NULL
  );

SELECT lives_ok(
  $$
    INSERT INTO public.steps (run_id, kind)
    VALUES
      ('22222222-2222-4222-8222-222222222222', 'retrieval'),
      ('22222222-2222-4222-8222-222222222222', 'filter'),
      ('22222222-2222-4222-8222-222222222222', 'reflect')
  $$,
  'retrieval, filter, and reflect are accepted step kinds'
);

SELECT results_eq(
  $$
    SELECT
      child.kind,
      child.tokens,
      child.cost_usd,
      child.input_json,
      parent.kind,
      parent.tokens,
      parent.cost_usd
    FROM public.steps AS child
    JOIN public.steps AS parent ON parent.id = child.parent_step_id
    WHERE child.id = '44444444-4444-4444-8444-444444444444'
  $$,
  $$
    VALUES (
      'tool_call'::text,
      20::integer,
      0.002345::numeric,
      '{"tool":"lookup"}'::jsonb,
      'llm_call'::text,
      100::integer,
      0.010000::numeric
    )
  $$,
  'postgres can read nested steps with tokens and cost'
);

SELECT throws_ok(
  $$
    INSERT INTO public.steps (run_id, kind)
    VALUES ('22222222-2222-4222-8222-222222222222', 'not-a-kind')
  $$,
  '23514',
  'new row for relation "steps" violates check constraint "steps_kind_check"',
  'steps.kind rejects a value outside the allowed set'
);

SELECT throws_ok(
  $$
    DELETE FROM public.prompt_versions
    WHERE id = '11111111-1111-4111-8111-111111111111'
  $$,
  '23503',
  'update or delete on table "prompt_versions" violates foreign key constraint "runs_prompt_version_id_fkey" on table "runs"',
  'a prompt version referenced by a run cannot be deleted'
);

SELECT ok(
  (
    SELECT count(*) = 3 AND bool_and(c.relrowsecurity)
    FROM pg_class AS c
    WHERE c.oid IN (
      'public.prompt_versions'::regclass,
      'public.runs'::regclass,
      'public.steps'::regclass
    )
  ),
  'row level security is enabled on prompt_versions, runs, and steps'
);

SELECT ok(
  NOT EXISTS (
    SELECT 1
    FROM pg_policy
    WHERE polrelid IN (
      'public.prompt_versions'::regclass,
      'public.runs'::regclass,
      'public.steps'::regclass
    )
  ),
  'prompt_versions, runs, and steps have no policies'
);

SELECT ok(
  (
    SELECT count(*) = 2 AND bool_and(a.atttypid = 'numeric'::regtype)
    FROM pg_attribute AS a
    WHERE a.attname = 'cost_usd'
      AND a.attrelid IN ('public.runs'::regclass, 'public.steps'::regclass)
      AND NOT a.attisdropped
  ),
  'cost_usd is numeric on runs and steps'
);

SELECT ok(
  EXISTS (
    SELECT 1
    FROM pg_index AS i
    JOIN pg_attribute AS a
      ON a.attrelid = i.indrelid
     AND a.attnum = ANY (i.indkey)
    WHERE i.indrelid = 'public.runs'::regclass
      AND a.attname = 'prompt_version_id'
  )
  AND EXISTS (
    SELECT 1
    FROM pg_index AS i
    JOIN pg_attribute AS a
      ON a.attrelid = i.indrelid
     AND a.attnum = ANY (i.indkey)
    WHERE i.indrelid = 'public.steps'::regclass
      AND a.attname = 'run_id'
  )
  AND EXISTS (
    SELECT 1
    FROM pg_index AS i
    JOIN pg_attribute AS a
      ON a.attrelid = i.indrelid
     AND a.attnum = ANY (i.indkey)
    WHERE i.indrelid = 'public.steps'::regclass
      AND a.attname = 'parent_step_id'
  ),
  'foreign key columns are indexed'
);

-- Grants are local to this rolled-back transaction. They make the empty read
-- come from row level security rather than a missing privilege.
GRANT SELECT, INSERT ON public.prompt_versions, public.runs, public.steps
  TO anon, authenticated;

SET LOCAL ROLE anon;

SELECT is_empty(
  $$SELECT id FROM public.prompt_versions$$,
  'anon cannot read prompt_versions'
);
SELECT is_empty(
  $$SELECT id FROM public.runs$$,
  'anon cannot read runs'
);
SELECT is_empty(
  $$SELECT id FROM public.steps$$,
  'anon cannot read steps'
);
SELECT throws_ok(
  $$
    INSERT INTO public.prompt_versions (name, version, content)
    VALUES ('blocked', '1', 'synthetic')
  $$,
  '42501',
  'new row violates row-level security policy for table "prompt_versions"',
  'anon cannot insert a prompt version'
);

SET LOCAL ROLE authenticated;

SELECT is_empty(
  $$SELECT id FROM public.prompt_versions$$,
  'authenticated cannot read prompt_versions'
);
SELECT is_empty(
  $$SELECT id FROM public.runs$$,
  'authenticated cannot read runs'
);
SELECT is_empty(
  $$SELECT id FROM public.steps$$,
  'authenticated cannot read steps'
);

RESET ROLE;
SET LOCAL ROLE service_role;

SELECT lives_ok(
  $$
    INSERT INTO public.steps (run_id, kind, tokens, cost_usd)
    VALUES ('22222222-2222-4222-8222-222222222222', 'reflect', 3, 0.000001)
  $$,
  'service_role can write a step'
);

RESET ROLE;
SET LOCAL ROLE postgres;

DELETE FROM public.runs
WHERE id = '22222222-2222-4222-8222-222222222222';

SELECT is_empty(
  $$SELECT id FROM public.steps$$,
  'deleting a run deletes its nested steps'
);

SELECT * FROM finish();
ROLLBACK;
