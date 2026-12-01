begin;
select plan(38);

select has_table('public', 'reps', 'reps table exists');
select has_table('public', 'accounts', 'accounts table exists');
select has_table('public', 'contacts', 'contacts table exists');
select has_table('public', 'leads', 'leads table exists');
select has_table('public', 'deals', 'deals table exists');
select has_table('public', 'activities', 'activities table exists');
select has_table('public', 'signals', 'signals table exists');

select ok(
  (
    select count(*) = 7
    from pg_class as c
    join pg_namespace as n on n.oid = c.relnamespace
    where n.nspname = 'public'
      and c.relkind = 'r'
      and c.relname in (
        'reps',
        'accounts',
        'contacts',
        'leads',
        'deals',
        'activities',
        'signals'
      )
      and c.relrowsecurity
  ),
  'rls is enabled on every crm table'
);

select is_empty(
  $$
    select tablename
    from pg_policies
    where schemaname = 'public'
      and tablename in (
        'reps',
        'accounts',
        'contacts',
        'leads',
        'deals',
        'activities',
        'signals'
      )
  $$,
  'crm tables have no policies'
);

select is(
  (
    select count(*)::integer
    from pg_constraint
    where contype = 'u'
      and connamespace = 'public'::regnamespace
      and pg_get_constraintdef(oid) = 'UNIQUE (source, source_id)'
  ),
  7,
  'every crm table has unique (source, source_id)'
);

select is(
  (
    select count(*)::integer
    from information_schema.columns
    where table_schema = 'public'
      and table_name in (
        'reps',
        'accounts',
        'contacts',
        'leads',
        'deals',
        'activities',
        'signals'
      )
      and column_name in ('source', 'source_id')
      and is_nullable = 'NO'
  ),
  14,
  'source and source_id are not null on every crm table'
);

select ok(
  (
    select
      exists (
        select 1
        from pg_attribute as a
        join pg_class as c on c.oid = a.attrelid
        join pg_namespace as n on n.oid = c.relnamespace
        join pg_type as t on t.oid = a.atttypid
        where n.nspname = 'public'
          and c.relname in (
            'reps',
            'accounts',
            'contacts',
            'leads',
            'deals',
            'activities',
            'signals'
          )
          and a.attname = 'id'
          and t.typname = 'uuid'
          and a.attnum > 0
          and not a.attisdropped
        having count(*) = 7
      )
      and exists (
        select 1
        from pg_attribute as a
        join pg_class as c on c.oid = a.attrelid
        join pg_namespace as n on n.oid = c.relnamespace
        join pg_type as t on t.oid = a.atttypid
        where n.nspname = 'public'
          and c.relname in (
            'reps',
            'accounts',
            'contacts',
            'leads',
            'deals',
            'activities',
            'signals'
          )
          and a.attname in ('created_at', 'updated_at')
          and t.typname = 'timestamptz'
          and a.attnum > 0
          and not a.attisdropped
        having count(*) = 14
      )
  ),
  'primary keys are uuid and timestamps are timestamptz'
);

select ok(
  exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'accounts' and column_name = 'segment'
  )
  and exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'accounts' and column_name = 'industry'
  )
  and exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'accounts' and column_name = 'region'
  )
  and exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'accounts' and column_name = 'size_band'
  )
  and exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'accounts' and column_name = 'account_score'
  )
  and exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'contacts' and column_name = 'role'
  )
  and exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'contacts' and column_name = 'seniority'
  )
  and exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'signals' and column_name = 'touches'
  )
  and exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'signals' and column_name = 'sessions'
  )
  and exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'signals' and column_name = 'page_views'
  ),
  'accounts, contacts, and signals have the requested columns'
);

select is_empty(
  $$
    select c.conrelid::regclass::text as table_name, a.attname as fk_column
    from pg_constraint as c
    join pg_attribute as a
      on a.attrelid = c.conrelid
      and a.attnum = any(c.conkey)
    where c.contype = 'f'
      and c.connamespace = 'public'::regnamespace
      and not exists (
        select 1
        from pg_index as i
        where i.indrelid = c.conrelid
          and a.attnum = any(i.indkey)
      )
  $$,
  'every foreign key column is indexed'
);

insert into public.reps (id, source, source_id, name, email)
values (
  '11111111-1111-4111-8111-111111111111',
  'synthetic',
  'rep-1',
  'Riley Synthetic',
  'riley.synthetic@example.com'
);

insert into public.accounts (
  id, source, source_id, name, segment, industry, region, size_band,
  account_score, owner_rep_id
) values (
  '22222222-2222-4222-8222-222222222222',
  'synthetic',
  'account-1',
  'Northwind Synthetic',
  'mid-market',
  'software',
  'northeast',
  '51-200',
  72,
  '11111111-1111-4111-8111-111111111111'
);

insert into public.contacts (
  id, source, source_id, account_id, name, email, role, seniority
) values (
  '33333333-3333-4333-8333-333333333333',
  'synthetic',
  'contact-1',
  '22222222-2222-4222-8222-222222222222',
  'Casey Synthetic',
  'casey.synthetic@example.com',
  'buyer',
  'director'
);

insert into public.leads (
  id, source, source_id, account_id, contact_id, owner_rep_id, status
) values (
  '44444444-4444-4444-8444-444444444444',
  'synthetic',
  'lead-1',
  '22222222-2222-4222-8222-222222222222',
  '33333333-3333-4333-8333-333333333333',
  '11111111-1111-4111-8111-111111111111',
  'new'
);

insert into public.deals (
  id, source, source_id, account_id, contact_id, owner_rep_id, name, stage, amount
) values (
  '55555555-5555-4555-8555-555555555555',
  'synthetic',
  'deal-1',
  '22222222-2222-4222-8222-222222222222',
  '33333333-3333-4333-8333-333333333333',
  '11111111-1111-4111-8111-111111111111',
  'Synthetic expansion',
  'qualify',
  12000
);

insert into public.activities (
  id, source, source_id, rep_id, account_id, contact_id, lead_id, deal_id,
  activity_type, occurred_at
) values (
  '66666666-6666-4666-8666-666666666666',
  'synthetic',
  'activity-1',
  '11111111-1111-4111-8111-111111111111',
  '22222222-2222-4222-8222-222222222222',
  '33333333-3333-4333-8333-333333333333',
  '44444444-4444-4444-8444-444444444444',
  '55555555-5555-4555-8555-555555555555',
  'email',
  '2026-01-15 15:00:00+00'
);

insert into public.signals (
  id, source, source_id, account_id, contact_id, touches, sessions, page_views, occurred_at
) values (
  '77777777-7777-4777-8777-777777777777',
  'synthetic',
  'signal-1',
  '22222222-2222-4222-8222-222222222222',
  '33333333-3333-4333-8333-333333333333',
  3,
  2,
  11,
  '2026-01-15 15:00:00+00'
);

select throws_ok(
  $$
    insert into public.reps (source, source_id, name)
    values ('synthetic', 'rep-1', 'Duplicate Synthetic')
  $$,
  '23505',
  null,
  'reps rejects a duplicate (source, source_id)'
);

select throws_ok(
  $$
    insert into public.contacts (source, source_id, account_id, name)
    values (
      'synthetic',
      'contact-missing',
      '99999999-9999-4999-8999-999999999999',
      'Missing Account'
    )
  $$,
  '23503',
  null,
  'contacts.account_id rejects an unknown account'
);

set local role service_role;

insert into public.reps (source, source_id, name)
values ('synthetic', 'rep-service', 'Service Synthetic');

reset role;

select is(
  (select count(*)::integer from public.reps),
  2,
  'postgres sees the seeded reps'
);
select is(
  (select count(*)::integer from public.accounts),
  1,
  'postgres sees the seeded account'
);
select is(
  (select count(*)::integer from public.contacts),
  1,
  'postgres sees the seeded contact'
);
select is(
  (select count(*)::integer from public.leads),
  1,
  'postgres sees the seeded lead'
);
select is(
  (select count(*)::integer from public.deals),
  1,
  'postgres sees the seeded deal'
);
select is(
  (select count(*)::integer from public.activities),
  1,
  'postgres sees the seeded activity'
);
select is(
  (select count(*)::integer from public.signals),
  1,
  'postgres sees the seeded signal'
);

set local role anon;

select throws_ok(
  $$select * from public.reps$$,
  '42501',
  null,
  'anon cannot read reps'
);
select throws_ok(
  $$select * from public.accounts$$,
  '42501',
  null,
  'anon cannot read accounts'
);
select throws_ok(
  $$select * from public.contacts$$,
  '42501',
  null,
  'anon cannot read contacts'
);
select throws_ok(
  $$select * from public.leads$$,
  '42501',
  null,
  'anon cannot read leads'
);
select throws_ok(
  $$select * from public.deals$$,
  '42501',
  null,
  'anon cannot read deals'
);
select throws_ok(
  $$select * from public.activities$$,
  '42501',
  null,
  'anon cannot read activities'
);
select throws_ok(
  $$select * from public.signals$$,
  '42501',
  null,
  'anon cannot read signals'
);

reset role;
set local role authenticated;

select throws_ok(
  $$select * from public.reps$$,
  '42501',
  null,
  'authenticated cannot read reps'
);
select throws_ok(
  $$select * from public.accounts$$,
  '42501',
  null,
  'authenticated cannot read accounts'
);
select throws_ok(
  $$select * from public.contacts$$,
  '42501',
  null,
  'authenticated cannot read contacts'
);
select throws_ok(
  $$select * from public.leads$$,
  '42501',
  null,
  'authenticated cannot read leads'
);
select throws_ok(
  $$select * from public.deals$$,
  '42501',
  null,
  'authenticated cannot read deals'
);
select throws_ok(
  $$select * from public.activities$$,
  '42501',
  null,
  'authenticated cannot read activities'
);
select throws_ok(
  $$select * from public.signals$$,
  '42501',
  null,
  'authenticated cannot read signals'
);

reset role;

select is(
  (select count(*)::integer from public.reps),
  2,
  'seeded reps are still present for postgres'
);

select * from finish();
rollback;
