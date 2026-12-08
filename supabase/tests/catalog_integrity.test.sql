begin;

insert into public.gym_organizations (id, name)
values ('00000000-0000-4000-8000-000000000101', 'Catalog integrity fixture');
insert into public.membership_plans (
  id, organization_id, code, name_ar, duration_months, default_price_minor
) values (
  '00000000-0000-4000-8000-000000000102',
  '00000000-0000-4000-8000-000000000101',
  'gym_only', 'جيم فقط', 1, 35000
);
insert into public.membership_types (
  id, organization_id, code, name_ar, duration_unit, duration_value
) values (
  '00000000-0000-4000-8000-000000000103',
  '00000000-0000-4000-8000-000000000101',
  'monthly', 'شهرية', 'months', 1
);
insert into public.plan_prices (
  id, organization_id, plan_id, membership_type_id, price_minor
) values (
  '00000000-0000-4000-8000-000000000104',
  '00000000-0000-4000-8000-000000000101',
  '00000000-0000-4000-8000-000000000102',
  '00000000-0000-4000-8000-000000000103', 35000
);
insert into public.members (
  id, organization_id, member_code, name, created_at
) values (
  '00000000-0000-4000-8000-000000000105',
  '00000000-0000-4000-8000-000000000101', 'CATALOG-TEST', 'Catalog Fixture', now()
);
insert into public.subscriptions (
  id, organization_id, member_id, plan_id, plan_name_snapshot, plan_code_snapshot,
  start_date, end_date_inclusive, original_price_minor, discount_type,
  discount_value, final_price_minor, status, created_at, row_version,
  plan_price_id, membership_type_id, membership_type_name_snapshot,
  membership_type_code_snapshot, duration_unit_snapshot, duration_value_snapshot
) values (
  '00000000-0000-4000-8000-000000000106',
  '00000000-0000-4000-8000-000000000101',
  '00000000-0000-4000-8000-000000000105',
  '00000000-0000-4000-8000-000000000102', 'جيم فقط', 'gym_only',
  date '2026-11-01', date '2026-11-30', 35000, null, 0, 35000, 'active', now(), 1,
  '00000000-0000-4000-8000-000000000104',
  '00000000-0000-4000-8000-000000000103', 'شهرية', 'monthly', 'months', 1
);

select plan(6);
select ok(
  exists (select 1 from pg_indexes
    where schemaname = 'public' and tablename = 'plan_prices'
      and indexname = 'plan_prices_one_active_pair'
      and indexdef ilike 'create unique index%'),
  'active package/type price combinations are uniquely indexed'
);
select throws_ok(
  $$insert into public.plan_prices (id, organization_id, plan_id, membership_type_id, price_minor)
    values ('00000000-0000-4000-8000-000000000107',
      '00000000-0000-4000-8000-000000000101',
      '00000000-0000-4000-8000-000000000102',
      '00000000-0000-4000-8000-000000000103', 36000)$$,
  '23505', null, 'duplicate active price for a package/type is rejected'
);
select throws_ok(
  $$insert into public.plan_prices (id, organization_id, plan_id, membership_type_id, price_minor, is_active)
    values ('00000000-0000-4000-8000-000000000108',
      '00000000-0000-4000-8000-000000000101',
      '00000000-0000-4000-8000-000000000102',
      '00000000-0000-4000-8000-000000000103', -1, false)$$,
  '23514', null, 'negative prices are rejected'
);
select throws_ok(
  $$insert into public.membership_types (id, organization_id, code, name_ar, duration_unit, duration_value)
    values ('00000000-0000-4000-8000-000000000109',
      '00000000-0000-4000-8000-000000000101',
      'invalid_week', 'Invalid', 'weeks', 1)$$,
  '23514', null, 'unsupported membership duration units are rejected'
);
select throws_ok(
  $$update public.subscriptions set membership_type_name_snapshot = 'Changed' where id = '00000000-0000-4000-8000-000000000106'$$,
  '23514', null, 'purchased membership snapshots cannot be rewritten'
);
select is(
  (select membership_type_name_snapshot from public.subscriptions
    where id = '00000000-0000-4000-8000-000000000106'),
  'شهرية', 'the original subscription snapshot remains unchanged after rejected update'
);
select * from finish();
rollback;
