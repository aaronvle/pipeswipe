begin;
select plan(68);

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
  ),
  'accounts and contacts have the requested columns'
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

select ok(
  (
    select is_nullable = 'YES'
    from information_schema.columns
    where table_schema = 'public' and table_name = 'reps' and column_name = 'name'
  )
  and (
    select is_nullable = 'YES'
    from information_schema.columns
    where table_schema = 'public' and table_name = 'contacts' and column_name = 'name'
  )
  and (
    select is_nullable = 'YES'
    from information_schema.columns
    where table_schema = 'public' and table_name = 'deals' and column_name = 'name'
  ),
  'rep, contact, and deal names are nullable'
);

select ok(
  (
    select is_nullable = 'YES'
    from information_schema.columns
    where table_schema = 'public' and table_name = 'signals' and column_name = 'account_id'
  )
  and exists (
    select 1 from information_schema.columns
    where table_schema = 'public'
      and table_name = 'signals'
      and column_name = 'lead_id'
      and is_nullable = 'YES'
  )
  and exists (
    select 1 from information_schema.columns
    where table_schema = 'public'
      and table_name = 'signals'
      and column_name = 'signal_type'
      and is_nullable = 'NO'
      and data_type = 'text'
  )
  and exists (
    select 1 from information_schema.columns
    where table_schema = 'public'
      and table_name = 'signals'
      and column_name = 'properties'
      and is_nullable = 'NO'
      and data_type = 'jsonb'
  )
  and not exists (
    select 1 from information_schema.columns
    where table_schema = 'public'
      and table_name = 'signals'
      and column_name in ('touches', 'sessions', 'page_views')
  ),
  'signals are one event per row'
);

select ok(
  exists (
    select 1 from information_schema.columns
    where table_schema = 'public'
      and table_name = 'deals'
      and column_name = 'lead_id'
      and is_nullable = 'YES'
  )
  and exists (
    select 1 from information_schema.columns
    where table_schema = 'public'
      and table_name = 'activities'
      and column_name = 'outcome'
      and data_type = 'text'
      and is_nullable = 'YES'
  ),
  'deals.lead_id and activities.outcome exist'
);

select is(
  (
    select count(*)::integer
    from pg_trigger as tg
    join pg_class as c on c.oid = tg.tgrelid
    join pg_namespace as n on n.oid = c.relnamespace
    join pg_proc as p on p.oid = tg.tgfoid
    join pg_namespace as pn on pn.oid = p.pronamespace
    where n.nspname = 'public'
      and not tg.tgisinternal
      and c.relname in (
        'reps',
        'accounts',
        'contacts',
        'leads',
        'deals',
        'activities',
        'signals'
      )
      and pn.nspname = 'extensions'
      and p.proname = 'moddatetime'
      and (tg.tgtype & 2) = 2
      and (tg.tgtype & 16) = 16
  ),
  7,
  'each crm table has a before update extensions.moddatetime trigger'
);

select is_empty(
  $$
    select r.role_name, t.table_name, p.privilege_name
    from (values ('anon'), ('authenticated')) as r(role_name)
    cross join (
      values
        ('reps'),
        ('accounts'),
        ('contacts'),
        ('leads'),
        ('deals'),
        ('activities'),
        ('signals')
    ) as t(table_name)
    cross join (
      values ('SELECT'), ('INSERT'), ('UPDATE'), ('DELETE'), ('TRUNCATE')
    ) as p(privilege_name)
    where has_table_privilege(
      r.role_name,
      format('%I.%I', 'public', t.table_name),
      p.privilege_name
    )
  $$,
  'anon and authenticated lack select, insert, update, delete, and truncate on crm tables'
);

select is_empty(
  $$
    select c.relname, r.rolname, priv.privilege_type
    from pg_class as c
    join pg_namespace as n on n.oid = c.relnamespace
    join lateral aclexplode(c.relacl) as priv on true
    join pg_roles as r on r.oid = priv.grantee
    where n.nspname = 'public'
      and c.relkind = 'r'
      and r.rolname in ('anon', 'authenticated')
  $$,
  'no ordinary public table grants a privilege to anon or authenticated'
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
  null,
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
  id, source, source_id, account_id, lead_id, contact_id, owner_rep_id,
  name, stage, amount
) values (
  '55555555-5555-4555-8555-555555555555',
  'synthetic',
  'deal-1',
  '22222222-2222-4222-8222-222222222222',
  '44444444-4444-4444-8444-444444444444',
  '33333333-3333-4333-8333-333333333333',
  '11111111-1111-4111-8111-111111111111',
  null,
  'qualify',
  12000
);

insert into public.activities (
  id, source, source_id, rep_id, account_id, contact_id, lead_id, deal_id,
  activity_type, outcome, occurred_at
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
  'sent',
  '2026-01-15 15:00:00+00'
);

insert into public.signals (
  id, source, source_id, account_id, contact_id, lead_id, signal_type,
  properties, occurred_at
) values (
  '77777777-7777-4777-8777-777777777777',
  'synthetic',
  'signal-1',
  '22222222-2222-4222-8222-222222222222',
  '33333333-3333-4333-8333-333333333333',
  '44444444-4444-4444-8444-444444444444',
  'page_view',
  '{"path": "/pricing"}'::jsonb,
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

select throws_ok(
  $$
    insert into public.reps (source, source_id)
    values ('   ', 'rep-blank')
  $$,
  '23514',
  null,
  'reps rejects a blank source'
);

select throws_ok(
  $$
    insert into public.deals (source, source_id, account_id, amount)
    values (
      'synthetic',
      'deal-negative',
      '22222222-2222-4222-8222-222222222222',
      -1
    )
  $$,
  '23514',
  null,
  'deals.amount rejects a negative value'
);

select throws_ok(
  $$
    insert into public.signals (source, source_id, signal_type)
    values ('synthetic', 'signal-bad', 'email')
  $$,
  '23514',
  null,
  'signals.signal_type allows touch, session, and page_view'
);

set local role service_role;

insert into public.reps (source, source_id, name)
values ('synthetic', 'rep-service', null);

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

alter table public.reps disable trigger reps_set_updated_at;
update public.reps
set updated_at = '2000-01-01 00:00:00+00'
where id = '11111111-1111-4111-8111-111111111111';
alter table public.reps enable trigger reps_set_updated_at;
update public.reps
set email = 'riley.updated@example.com'
where id = '11111111-1111-4111-8111-111111111111';
select ok(
  (
    select updated_at > timestamptz '2000-01-01 00:00:00+00'
    from public.reps
    where id = '11111111-1111-4111-8111-111111111111'
  ),
  'reps.updated_at moves on update'
);

alter table public.accounts disable trigger accounts_set_updated_at;
update public.accounts
set updated_at = '2000-01-01 00:00:00+00'
where id = '22222222-2222-4222-8222-222222222222';
alter table public.accounts enable trigger accounts_set_updated_at;
update public.accounts
set segment = 'enterprise'
where id = '22222222-2222-4222-8222-222222222222';
select ok(
  (
    select updated_at > timestamptz '2000-01-01 00:00:00+00'
    from public.accounts
    where id = '22222222-2222-4222-8222-222222222222'
  ),
  'accounts.updated_at moves on update'
);

alter table public.contacts disable trigger contacts_set_updated_at;
update public.contacts
set updated_at = '2000-01-01 00:00:00+00'
where id = '33333333-3333-4333-8333-333333333333';
alter table public.contacts enable trigger contacts_set_updated_at;
update public.contacts
set role = 'champion'
where id = '33333333-3333-4333-8333-333333333333';
select ok(
  (
    select updated_at > timestamptz '2000-01-01 00:00:00+00'
    from public.contacts
    where id = '33333333-3333-4333-8333-333333333333'
  ),
  'contacts.updated_at moves on update'
);

alter table public.leads disable trigger leads_set_updated_at;
update public.leads
set updated_at = '2000-01-01 00:00:00+00'
where id = '44444444-4444-4444-8444-444444444444';
alter table public.leads enable trigger leads_set_updated_at;
update public.leads
set status = 'working'
where id = '44444444-4444-4444-8444-444444444444';
select ok(
  (
    select updated_at > timestamptz '2000-01-01 00:00:00+00'
    from public.leads
    where id = '44444444-4444-4444-8444-444444444444'
  ),
  'leads.updated_at moves on update'
);

alter table public.deals disable trigger deals_set_updated_at;
update public.deals
set updated_at = '2000-01-01 00:00:00+00'
where id = '55555555-5555-4555-8555-555555555555';
alter table public.deals enable trigger deals_set_updated_at;
update public.deals
set stage = 'propose'
where id = '55555555-5555-4555-8555-555555555555';
select ok(
  (
    select updated_at > timestamptz '2000-01-01 00:00:00+00'
    from public.deals
    where id = '55555555-5555-4555-8555-555555555555'
  ),
  'deals.updated_at moves on update'
);

alter table public.activities disable trigger activities_set_updated_at;
update public.activities
set updated_at = '2000-01-01 00:00:00+00'
where id = '66666666-6666-4666-8666-666666666666';
alter table public.activities enable trigger activities_set_updated_at;
update public.activities
set outcome = 'replied'
where id = '66666666-6666-4666-8666-666666666666';
select ok(
  (
    select updated_at > timestamptz '2000-01-01 00:00:00+00'
    from public.activities
    where id = '66666666-6666-4666-8666-666666666666'
  ),
  'activities.updated_at moves on update'
);

alter table public.signals disable trigger signals_set_updated_at;
update public.signals
set updated_at = '2000-01-01 00:00:00+00'
where id = '77777777-7777-4777-8777-777777777777';
alter table public.signals enable trigger signals_set_updated_at;
update public.signals
set properties = '{"path": "/demo"}'::jsonb
where id = '77777777-7777-4777-8777-777777777777';
select ok(
  (
    select updated_at > timestamptz '2000-01-01 00:00:00+00'
    from public.signals
    where id = '77777777-7777-4777-8777-777777777777'
  ),
  'signals.updated_at moves on update'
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

select throws_ok(
  $$truncate table public.reps$$,
  '42501',
  null,
  'anon cannot truncate reps'
);
select throws_ok(
  $$truncate table public.accounts$$,
  '42501',
  null,
  'anon cannot truncate accounts'
);
select throws_ok(
  $$truncate table public.contacts$$,
  '42501',
  null,
  'anon cannot truncate contacts'
);
select throws_ok(
  $$truncate table public.leads$$,
  '42501',
  null,
  'anon cannot truncate leads'
);
select throws_ok(
  $$truncate table public.deals$$,
  '42501',
  null,
  'anon cannot truncate deals'
);
select throws_ok(
  $$truncate table public.activities$$,
  '42501',
  null,
  'anon cannot truncate activities'
);
select throws_ok(
  $$truncate table public.signals$$,
  '42501',
  null,
  'anon cannot truncate signals'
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

select throws_ok(
  $$truncate table public.reps$$,
  '42501',
  null,
  'authenticated cannot truncate reps'
);
select throws_ok(
  $$truncate table public.accounts$$,
  '42501',
  null,
  'authenticated cannot truncate accounts'
);
select throws_ok(
  $$truncate table public.contacts$$,
  '42501',
  null,
  'authenticated cannot truncate contacts'
);
select throws_ok(
  $$truncate table public.leads$$,
  '42501',
  null,
  'authenticated cannot truncate leads'
);
select throws_ok(
  $$truncate table public.deals$$,
  '42501',
  null,
  'authenticated cannot truncate deals'
);
select throws_ok(
  $$truncate table public.activities$$,
  '42501',
  null,
  'authenticated cannot truncate activities'
);
select throws_ok(
  $$truncate table public.signals$$,
  '42501',
  null,
  'authenticated cannot truncate signals'
);

reset role;

select is(
  (select count(*)::integer from public.reps),
  2,
  'seeded reps are still present for postgres'
);

select * from finish();
rollback;
