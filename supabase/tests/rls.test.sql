begin;
insert into auth.users (id, aud, role, email, encrypted_password)
values
  ('00000000-0000-4000-8000-000000000002', 'authenticated', 'authenticated',
   'owner-pgtap@example.test', 'unused-test-only'),
  ('00000000-0000-4000-8000-000000000003', 'authenticated', 'authenticated',
   'staff-pgtap@example.test', 'unused-test-only');
insert into public.gym_organizations (id, name)
values ('00000000-0000-4000-8000-000000000001', 'pgTAP fixture');
insert into public.gym_user_roles (organization_id, user_id, role)
values
  ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000002', 'owner'),
  ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000003', 'staff_sync');
insert into public.gym_devices (id, organization_id, user_id)
values ('00000000-0000-4000-8000-000000000005',
        '00000000-0000-4000-8000-000000000001',
        '00000000-0000-4000-8000-000000000003');
insert into public.members (id, organization_id, member_code, name, created_at)
values ('00000000-0000-4000-8000-000000000004',
        '00000000-0000-4000-8000-000000000001', 'T-GYM-TEST', 'Fixture Member', now());

create temporary table sync_test_requests (
  request_name text primary key,
  operation_id uuid not null,
  sequence bigint not null,
  payload text not null,
  payload_hash text not null
);
insert into sync_test_requests
with requests(request_name, operation_id, sequence, entity_id, name) as (
  values
    ('first', '00000000-0000-4000-8000-000000000011'::uuid, 1::bigint,
     '00000000-0000-4000-8000-000000000006'::uuid, 'Sync Fixture Member'),
    ('tampered', '00000000-0000-4000-8000-000000000011'::uuid, 1::bigint,
     '00000000-0000-4000-8000-000000000004'::uuid, 'Tampered Fixture Member'),
    ('out_of_order', '00000000-0000-4000-8000-000000000012'::uuid, 3::bigint,
     '00000000-0000-4000-8000-000000000006'::uuid, 'Out Of Order Member')
), payloads as (
  select request_name, operation_id, sequence,
    jsonb_build_object(
      'version', 1,
      'operation_id', operation_id,
      'actor_id', 'local-test-staff',
      'action', 'create',
      'entity_type', 'member',
      'entity_id', entity_id,
      'occurred_at', '2026-11-21T08:00:00Z',
      'prior', null,
      'next', jsonb_build_object('member_code', 'SYNC-TEST', 'name', name, 'phone', '')
    )::text as payload
  from requests
)
select request_name, operation_id, sequence, payload,
  encode(extensions.digest(convert_to(payload, 'UTF8'), 'sha256'), 'hex')
from payloads;
grant select on sync_test_requests to authenticated;

select plan(32);

select ok(
  (select relrowsecurity from pg_class where oid = 'public.members'::regclass),
  'members has row level security enabled'
);
select ok(
  (select relrowsecurity from pg_class where oid = 'public.owner_read_model'::regclass),
  'owner projection has row level security enabled'
);
select ok(
  (select relrowsecurity from pg_class where oid = 'public.payments'::regclass),
  'payment rows have row level security enabled'
);
select ok(
  (select relrowsecurity from pg_class where oid = 'public.refunds'::regclass),
  'refund rows have row level security enabled'
);
select ok(
  exists (select 1 from pg_constraint
    where conrelid = 'public.attendance_visits'::regclass
      and contype = 'u'
      and pg_get_constraintdef(oid) like '%member_id, business_date%'),
  'visits are unique per member and calendar date'
);
select ok(
  exists (select 1 from pg_constraint
    where conrelid = 'public.payments'::regclass
      and contype = 'c'
      and pg_get_constraintdef(oid) like '%amount_minor > 0%'),
  'payments must be positive amounts'
);
select ok(not has_table_privilege('anon', 'public.members', 'select'),
  'anonymous users cannot read member records');
select ok(not has_table_privilege('anon', 'public.owner_read_model', 'select'),
  'anonymous users cannot read owner projections');
select ok(has_table_privilege('authenticated', 'public.members', 'select'),
  'authenticated users receive SELECT only, subject to RLS');
select ok(not has_table_privilege('authenticated', 'public.members', 'insert'),
  'authenticated users cannot directly insert members');
select ok(not has_table_privilege('authenticated', 'public.payments', 'update'),
  'authenticated users cannot directly alter payment history');
select ok(not has_table_privilege('authenticated', 'public.refunds', 'delete'),
  'authenticated users cannot delete refunds');
select ok(not has_function_privilege(
  'anon',
  'public.apply_sync_operation(uuid,bigint,integer,text,text)',
  'execute'
), 'anonymous callers cannot invoke the sync RPC');
select ok(has_function_privilege(
  'authenticated',
  'public.apply_sync_operation(uuid,bigint,integer,text,text)',
  'execute'
), 'authenticated callers may use only the validated sync RPC');
select ok(not has_function_privilege(
  'anon', 'public.is_gym_owner(uuid)', 'execute'
), 'anonymous callers cannot inspect owner membership');
select ok(
  exists (select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'members'
      and policyname = 'owner_reads_members'
      and roles = array['authenticated']::name[]),
  'member reads use the authenticated owner policy'
);
select ok(
  (select relrowsecurity from pg_class where oid = 'public.membership_types'::regclass),
  'membership types have row level security enabled'
);
select ok(
  (select relrowsecurity from pg_class where oid = 'public.plan_prices'::regclass),
  'package prices have row level security enabled'
);
select ok(
  exists (select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'plan_prices'
      and policyname = 'owner_reads_plan_prices'
      and roles = array['authenticated']::name[]),
  'price reads use the authenticated owner policy'
);
select ok(not has_table_privilege('anon', 'public.plan_prices', 'select'),
  'anonymous users cannot read catalog prices');
select ok(has_table_privilege('authenticated', 'public.plan_prices', 'select'),
  'authenticated owners receive SELECT on catalog prices subject to RLS');
select ok(not has_table_privilege('authenticated', 'public.plan_prices', 'insert'),
  'authenticated users cannot directly mutate catalog prices');
select ok(
  exists (select 1 from pg_indexes
    where schemaname = 'public'
      and tablename = 'plan_prices'
      and indexname = 'plan_prices_one_active_pair'
      and indexdef ilike 'create unique index%'),
  'only one active, unarchived price exists per package/type'
);

set local role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000002', true);
select is((select count(*)::integer from public.members), 1,
  'an authenticated owner can read members in the assigned organization');
reset role;

set local role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000003', true);
select is((select count(*)::integer from public.members), 0,
  'a staff sync identity cannot read owner-only member records');
select is((
  select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'status'
  from pg_temp.sync_test_requests where request_name = 'first'
), 'accepted', 'assigned staff device can upload a valid operation');
select is((
  select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'duplicate'
  from pg_temp.sync_test_requests where request_name = 'first'
), 'true', 'replaying the same operation returns its original receipt');
select throws_ok(
  $$select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)
    from pg_temp.sync_test_requests where request_name = 'tampered'$$,
  '22000', null, 'reusing an operation id with a different hash is rejected'
);
select throws_ok(
  $$select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)
    from pg_temp.sync_test_requests where request_name = 'out_of_order'$$,
  '22000', null, 'out-of-order operation sequence is rejected'
);
reset role;

set local role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000002', true);
select is((
  select state->>'name' from public.owner_read_model
  where entity_type = 'member'
    and entity_id = '00000000-0000-4000-8000-000000000006'
), 'Sync Fixture Member', 'owner can read the committed read-only projection');
select is((
  select name from public.members
  where organization_id = '00000000-0000-4000-8000-000000000001'
    and id = '00000000-0000-4000-8000-000000000006'
), 'Sync Fixture Member', 'accepted member operation updates the canonical member row');
select throws_ok(
  $$select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)
    from pg_temp.sync_test_requests where request_name = 'first'$$,
  '42501', null, 'owner identity cannot upload staff sync operations'
);
reset role;

select * from finish();
rollback;

