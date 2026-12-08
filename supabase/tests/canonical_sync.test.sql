begin;

insert into auth.users (id, aud, role, email, encrypted_password)
values
  ('00000000-0000-4000-8000-000000000201', 'authenticated', 'authenticated', 'canonical-owner@example.test', 'unused-test-only'),
  ('00000000-0000-4000-8000-000000000202', 'authenticated', 'authenticated', 'canonical-staff@example.test', 'unused-test-only');
insert into public.gym_organizations (id, name)
values ('00000000-0000-4000-8000-000000000203', 'Canonical sync test');
insert into public.gym_user_roles (organization_id, user_id, role)
values
  ('00000000-0000-4000-8000-000000000203', '00000000-0000-4000-8000-000000000201', 'owner'),
  ('00000000-0000-4000-8000-000000000203', '00000000-0000-4000-8000-000000000202', 'staff_sync');
insert into public.gym_devices (id, organization_id, user_id)
values ('00000000-0000-4000-8000-000000000204', '00000000-0000-4000-8000-000000000203', '00000000-0000-4000-8000-000000000202');
insert into public.membership_plans (
  id, organization_id, code, name_ar, duration_months, default_price_minor
) values (
  '00000000-0000-4000-8000-000000000205', '00000000-0000-4000-8000-000000000203',
  'gym_only', 'Gym Only', 1, 35000
);
insert into public.membership_types (
  id, organization_id, code, name_ar, duration_unit, duration_value
) values (
  '00000000-0000-4000-8000-000000000206', '00000000-0000-4000-8000-000000000203',
  'monthly', 'Monthly', 'months', 1
);
insert into public.plan_prices (
  id, organization_id, plan_id, membership_type_id, price_minor
) values (
  '00000000-0000-4000-8000-000000000207', '00000000-0000-4000-8000-000000000203',
  '00000000-0000-4000-8000-000000000205', '00000000-0000-4000-8000-000000000206', 35000
);
insert into public.attendance_override_reasons (organization_id, code, label_ar, enabled)
values ('00000000-0000-4000-8000-000000000203', 'management_approval', 'Management approval', true);

create temporary table canonical_sync_requests (
  request_name text primary key,
  operation_id uuid not null,
  sequence bigint not null,
  payload text not null,
  payload_hash text not null
);
with requests(request_name, operation_id, sequence, entity_type, action, entity_id, next_state) as (
  values
    ('member', '00000000-0000-4000-8000-000000000221'::uuid, 1::bigint, 'member', 'create', '00000000-0000-4000-8000-000000000208'::uuid,
      jsonb_build_object('member_code', 'CANONICAL-TEST', 'name', 'Canonical Member', 'phone', '01000000000', 'notes', null, 'created_at', now()::text)),
    ('subscription', '00000000-0000-4000-8000-000000000222'::uuid, 2::bigint, 'subscription', 'create', '00000000-0000-4000-8000-000000000209'::uuid,
      jsonb_build_object('member_id', '00000000-0000-4000-8000-000000000208', 'plan_id', '00000000-0000-4000-8000-000000000205', 'plan_name', 'Gym Only', 'plan_code', 'gym_only', 'plan_price_id', '00000000-0000-4000-8000-000000000207', 'membership_type_id', '00000000-0000-4000-8000-000000000206', 'membership_type_code', 'monthly', 'membership_type_name', 'Monthly', 'duration_unit', 'months', 'duration_value', 1, 'previous_subscription_id', null, 'start_date', to_char(date_trunc('month', timezone('Africa/Cairo', now()))::date, 'YYYY-MM-DD'), 'end_date_inclusive', to_char(public.membership_end_date_inclusive(date_trunc('month', timezone('Africa/Cairo', now()))::date, 'months', 1), 'YYYY-MM-DD'), 'list_price_minor', 35000, 'discount_type', null, 'discount_value', 0, 'final_price_minor', 35000, 'status', 'active', 'created_at', now()::text)),
    ('payment', '00000000-0000-4000-8000-000000000223'::uuid, 3::bigint, 'payment', 'record', '00000000-0000-4000-8000-000000000210'::uuid,
      jsonb_build_object('subscription_id', '00000000-0000-4000-8000-000000000209', 'amount_minor', 10000, 'method', 'cash', 'paid_at', now()::text)),
    ('refund', '00000000-0000-4000-8000-000000000224'::uuid, 4::bigint, 'refund', 'refund', '00000000-0000-4000-8000-000000000211'::uuid,
      jsonb_build_object('payment_id', '00000000-0000-4000-8000-000000000210', 'subscription_id', '00000000-0000-4000-8000-000000000209', 'amount_minor', 5000, 'method', 'cash', 'refunded_at', now()::text, 'reason', 'Test correction')),
    ('archive_price', '00000000-0000-4000-8000-000000000225'::uuid, 5::bigint, 'plan_price', 'archive', '00000000-0000-4000-8000-000000000207'::uuid,
      jsonb_build_object('archived_at', now()::text, 'is_active', false)),
    ('replace_price', '00000000-0000-4000-8000-000000000226'::uuid, 6::bigint, 'plan_price', 'create', '00000000-0000-4000-8000-000000000212'::uuid,
      jsonb_build_object('plan_id', '00000000-0000-4000-8000-000000000205', 'membership_type_id', '00000000-0000-4000-8000-000000000206', 'price_minor', 36000)),
    ('freeze', '00000000-0000-4000-8000-000000000227'::uuid, 7::bigint, 'membership_freeze', 'create', '00000000-0000-4000-8000-000000000213'::uuid,
      jsonb_build_object('member_id', '00000000-0000-4000-8000-000000000208', 'subscription_id', '00000000-0000-4000-8000-000000000209', 'start_date', to_char(timezone('Africa/Cairo', now())::date, 'YYYY-MM-DD'), 'end_date', to_char(timezone('Africa/Cairo', now())::date, 'YYYY-MM-DD'), 'extends_expiry', false)),
    ('check_in', '00000000-0000-4000-8000-000000000228'::uuid, 8::bigint, 'attendance_visit', 'check_in', '00000000-0000-4000-8000-000000000214'::uuid,
      jsonb_build_object('member_id', '00000000-0000-4000-8000-000000000208', 'subscription_id', '00000000-0000-4000-8000-000000000209', 'business_date', to_char(timezone('Africa/Cairo', now())::date, 'YYYY-MM-DD'), 'check_in_at', now()::text, 'auto_checkout_due_at', (now() + interval '60 minutes')::text, 'override_reason_code', 'management_approval', 'eligibility_snapshot', '{"eligible":false,"frozen":true}')),
    ('checkout', '00000000-0000-4000-8000-000000000229'::uuid, 9::bigint, 'attendance_visit', 'checkout', '00000000-0000-4000-8000-000000000214'::uuid,
      jsonb_build_object('check_out_at', (now() + interval '30 minutes')::text, 'checkout_type', 'manual')),
    ('cancel_freeze', '00000000-0000-4000-8000-000000000230'::uuid, 10::bigint, 'membership_freeze', 'cancel', '00000000-0000-4000-8000-000000000213'::uuid,
      jsonb_build_object('status', 'cancelled', 'reason', 'Test correction', 'cancelled_at', now()::text, 'opportunity_returned', true)),
    ('cancel_subscription', '00000000-0000-4000-8000-000000000231'::uuid, 11::bigint, 'subscription', 'cancel', '00000000-0000-4000-8000-000000000209'::uuid,
      jsonb_build_object('status', 'cancelled', 'effective_at', now()::text, 'reason', 'Test cancellation')),
    ('restore_subscription', '00000000-0000-4000-8000-000000000232'::uuid, 12::bigint, 'subscription', 'restore', '00000000-0000-4000-8000-000000000209'::uuid,
      jsonb_build_object('status', 'active')),
    ('new_plan', '00000000-0000-4000-8000-000000000233'::uuid, 13::bigint, 'membership_plan', 'create', '00000000-0000-4000-8000-000000000215'::uuid,
      jsonb_build_object('code', 'future_plan', 'name_ar', 'Future Plan', 'description', 'Test package')),
    ('update_plan', '00000000-0000-4000-8000-000000000234'::uuid, 14::bigint, 'membership_plan', 'update', '00000000-0000-4000-8000-000000000215'::uuid,
      jsonb_build_object('code', 'future_plan', 'name_ar', 'Updated Plan', 'description', 'Test package updated')),
    ('deactivate_plan', '00000000-0000-4000-8000-000000000235'::uuid, 15::bigint, 'membership_plan', 'deactivate', '00000000-0000-4000-8000-000000000215'::uuid,
      jsonb_build_object('is_active', false)),
    ('activate_plan', '00000000-0000-4000-8000-000000000236'::uuid, 16::bigint, 'membership_plan', 'activate', '00000000-0000-4000-8000-000000000215'::uuid,
      jsonb_build_object('is_active', true)),
    ('new_type', '00000000-0000-4000-8000-000000000237'::uuid, 17::bigint, 'membership_type', 'create', '00000000-0000-4000-8000-000000000216'::uuid,
      jsonb_build_object('code', 'custom_15', 'name_ar', 'Custom 15', 'duration_unit', 'days', 'duration_value', 15)),
    ('update_type', '00000000-0000-4000-8000-000000000238'::uuid, 18::bigint, 'membership_type', 'update', '00000000-0000-4000-8000-000000000216'::uuid,
      jsonb_build_object('code', 'custom_15', 'name_ar', 'Custom 20', 'duration_unit', 'days', 'duration_value', 20)),
    ('deactivate_type', '00000000-0000-4000-8000-000000000239'::uuid, 19::bigint, 'membership_type', 'deactivate', '00000000-0000-4000-8000-000000000216'::uuid,
      jsonb_build_object('is_active', false)),
    ('activate_type', '00000000-0000-4000-8000-000000000240'::uuid, 20::bigint, 'membership_type', 'activate', '00000000-0000-4000-8000-000000000216'::uuid,
      jsonb_build_object('is_active', true)),
    ('new_custom_price', '00000000-0000-4000-8000-000000000241'::uuid, 21::bigint, 'plan_price', 'create', '00000000-0000-4000-8000-000000000217'::uuid,
      jsonb_build_object('plan_id', '00000000-0000-4000-8000-000000000215', 'membership_type_id', '00000000-0000-4000-8000-000000000216', 'price_minor', 12345)),
    ('delete_custom_price', '00000000-0000-4000-8000-000000000242'::uuid, 22::bigint, 'plan_price', 'delete', '00000000-0000-4000-8000-000000000217'::uuid,
      jsonb_build_object('deleted', true)),
    ('delete_plan', '00000000-0000-4000-8000-000000000243'::uuid, 23::bigint, 'membership_plan', 'delete', '00000000-0000-4000-8000-000000000215'::uuid,
      jsonb_build_object('deleted', true)),
    ('delete_type', '00000000-0000-4000-8000-000000000244'::uuid, 24::bigint, 'membership_type', 'delete', '00000000-0000-4000-8000-000000000216'::uuid,
      jsonb_build_object('deleted', true)),
    ('archive_member', '00000000-0000-4000-8000-000000000246'::uuid, 25::bigint, 'member', 'archive', '00000000-0000-4000-8000-000000000208'::uuid,
      jsonb_build_object('archived_at', now()::text)),
    ('restore_member', '00000000-0000-4000-8000-000000000247'::uuid, 26::bigint, 'member', 'restore', '00000000-0000-4000-8000-000000000208'::uuid,
      jsonb_build_object('archived_at', null, 'restored_at', now()::text)),
    ('resume_test_freeze', '00000000-0000-4000-8000-000000000248'::uuid, 27::bigint, 'membership_freeze', 'create', '00000000-0000-4000-8000-000000000249'::uuid,
      jsonb_build_object('member_id', '00000000-0000-4000-8000-000000000208', 'subscription_id', '00000000-0000-4000-8000-000000000209', 'start_date', to_char(timezone('Africa/Cairo', now())::date, 'YYYY-MM-DD'), 'end_date', to_char(timezone('Africa/Cairo', now())::date, 'YYYY-MM-DD'), 'extends_expiry', false)),
    ('resume_freeze', '00000000-0000-4000-8000-000000000250'::uuid, 28::bigint, 'membership_freeze', 'resume', '00000000-0000-4000-8000-000000000249'::uuid,
      jsonb_build_object('status', 'resumed', 'resumed_at', now()::text, 'opportunity_returned', false)),
    ('bad_catalog', '00000000-0000-4000-8000-000000000245'::uuid, 29::bigint, 'membership_plan', 'update', '00000000-0000-4000-8000-000000000218'::uuid,
      jsonb_build_object('code', 'missing_plan', 'name_ar', 'Missing', 'description', null))
), payloads as (
  select request_name, operation_id, sequence,
    jsonb_build_object(
      'version', 1, 'operation_id', operation_id, 'actor_id', '00000000-0000-4000-8000-000000000202',
      'action', action, 'entity_type', entity_type, 'entity_id', entity_id,
      'occurred_at', now()::text, 'prior', null, 'next', next_state
    )::text as payload
  from requests
)
insert into canonical_sync_requests
select request_name, operation_id, sequence, payload,
  encode(extensions.digest(convert_to(payload, 'UTF8'), 'sha256'), 'hex')
from payloads;
grant select on canonical_sync_requests to authenticated;

select plan(49);
select is(public.membership_end_date_inclusive(date '2024-01-31', 'months', 1), date '2024-02-28',
  'server computes clipped inclusive calendar-month boundaries');
select is(public.membership_end_date_inclusive(date '2024-02-01', 'days', 15), date '2024-02-15',
  'server computes exact day durations inclusively');

set local role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000202', true);
select is((select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'status'
  from canonical_sync_requests where request_name = 'member'), 'accepted',
  'member create commits through the sync RPC');
select is((select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'status'
  from canonical_sync_requests where request_name = 'subscription'), 'accepted',
  'subscription create commits through the sync RPC');
select throws_ok($$select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)
  from canonical_sync_requests where request_name = 'payment'$$,
  '42501', null, 'staff without financial permission cannot upload a payment');
reset role;
update public.gym_user_roles set can_manage_finance = true
  where organization_id = '00000000-0000-4000-8000-000000000203'
    and user_id = '00000000-0000-4000-8000-000000000202';
set local role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000202', true);
select is((select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'status'
  from canonical_sync_requests where request_name = 'payment'), 'accepted',
  'authorized staff can upload a canonical payment');
select is((select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'duplicate'
  from canonical_sync_requests where request_name = 'payment'), 'true',
  'payment replay returns the idempotent receipt');
select is((select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'status'
  from canonical_sync_requests where request_name = 'refund'), 'accepted',
  'partial refund applies to canonical refund and payment tables');
select is((select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'status'
  from canonical_sync_requests where request_name = 'archive_price'), 'accepted',
  'referenced price is archived instead of rewritten');
select is((select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'status'
  from canonical_sync_requests where request_name = 'replace_price'), 'accepted',
  'price replacement creates a new active catalog row');
select is((select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'status'
  from canonical_sync_requests where request_name = 'freeze'), 'accepted',
  'freeze creation updates canonical membership-freeze records');
select is((select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'status'
  from canonical_sync_requests where request_name = 'check_in'), 'accepted',
  'ineligible attendance requires and accepts the enabled override reason');
select is((select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'status'
  from canonical_sync_requests where request_name = 'checkout'), 'accepted',
  'manual checkout updates the canonical attendance visit');
select is((select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'status'
  from canonical_sync_requests where request_name = 'cancel_freeze'), 'accepted',
  'freeze cancellation is written canonically and returns the opportunity');
select is((select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'status'
  from canonical_sync_requests where request_name = 'cancel_subscription'), 'accepted',
  'subscription cancellation changes only its canonical status');
select is((select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'status'
  from canonical_sync_requests where request_name = 'restore_subscription'), 'accepted',
  'subscription restoration does not create duplicate payments');
select is((select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'status'
  from canonical_sync_requests where request_name = 'new_plan'), 'accepted',
  'package creation applies to the canonical catalog');
select is((select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'status'
  from canonical_sync_requests where request_name = 'update_plan'), 'accepted',
  'package edit applies to the canonical catalog');
select is((select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'status'
  from canonical_sync_requests where request_name = 'deactivate_plan'), 'accepted',
  'package deactivation applies to the canonical catalog');
select is((select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'status'
  from canonical_sync_requests where request_name = 'activate_plan'), 'accepted',
  'package activation applies to the canonical catalog');
select is((select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'status'
  from canonical_sync_requests where request_name = 'new_type'), 'accepted',
  'membership type creation applies to the canonical catalog');
select is((select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'status'
  from canonical_sync_requests where request_name = 'update_type'), 'accepted',
  'membership type duration updates apply to the canonical catalog');
select is((select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'status'
  from canonical_sync_requests where request_name = 'deactivate_type'), 'accepted',
  'membership type deactivation applies to the canonical catalog');
select is((select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'status'
  from canonical_sync_requests where request_name = 'activate_type'), 'accepted',
  'membership type activation applies to the canonical catalog');
select is((select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'status'
  from canonical_sync_requests where request_name = 'new_custom_price'), 'accepted',
  'custom package/type price creation applies canonically');
select is((select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'status'
  from canonical_sync_requests where request_name = 'delete_custom_price'), 'accepted',
  'unused price deletion applies canonically');
select is((select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'status'
  from canonical_sync_requests where request_name = 'delete_plan'), 'accepted',
  'unused package deletion applies canonically');
select is((select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'status'
  from canonical_sync_requests where request_name = 'delete_type'), 'accepted',
  'unused membership type deletion applies canonically');
select is((select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'status'
  from canonical_sync_requests where request_name = 'archive_member'), 'accepted',
  'member archival updates the canonical member row');
select is((select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'status'
  from canonical_sync_requests where request_name = 'restore_member'), 'accepted',
  'member restoration clears the canonical archive state');
select is((select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'status'
  from canonical_sync_requests where request_name = 'resume_test_freeze'), 'accepted',
  'a new freeze is accepted after the cancelled freeze returned its opportunity');
select is((select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)->>'status'
  from canonical_sync_requests where request_name = 'resume_freeze'), 'accepted',
  'resuming a freeze preserves its consumed lifetime opportunity');
select throws_ok($$select public.apply_sync_operation(operation_id, sequence, 1, payload, payload_hash)
  from canonical_sync_requests where request_name = 'bad_catalog'$$,
  '23503', null, 'failed canonical write rejects the receipt');
reset role;
select is((select count(*)::integer from public.members where id = '00000000-0000-4000-8000-000000000208'), 1,
  'member exists in the canonical table');
select is((select final_price_minor from public.subscriptions where id = '00000000-0000-4000-8000-000000000209'), 35000::bigint,
  'canonical subscription retains its purchased price snapshot');
select is((select end_date_inclusive from public.subscriptions where id = '00000000-0000-4000-8000-000000000209'),
  public.membership_end_date_inclusive(date_trunc('month', timezone('Africa/Cairo', now()))::date, 'months', 1),
  'canonical subscription stores the validated inclusive end date');
select is((select count(*)::integer from public.payments where id = '00000000-0000-4000-8000-000000000210'), 1,
  'replayed payment is not duplicated in canonical accounting');
select is((select amount_minor from public.payments where id = '00000000-0000-4000-8000-000000000210'), 10000::bigint,
  'payment amount is stored in canonical minor units');
select is((select amount_minor from public.refunds where id = '00000000-0000-4000-8000-000000000211'), 5000::bigint,
  'canonical refund preserves exact minor units');
select is((select price_minor from public.plan_prices where id = '00000000-0000-4000-8000-000000000212'), 36000::bigint,
  'new current price is stored without altering the subscription snapshot');
select is((select override_reason_code from public.attendance_visits where id = '00000000-0000-4000-8000-000000000214'),
  'management_approval', 'attendance override reason is persisted canonically');
select is((select checkout_type from public.attendance_visits where id = '00000000-0000-4000-8000-000000000214'),
  'manual', 'manual checkout type is retained distinctly');
select is((select count(*)::integer from public.payments where subscription_id = '00000000-0000-4000-8000-000000000209'), 1,
  'restoration preserves the single original payment');
select is((select archived_at from public.members where id = '00000000-0000-4000-8000-000000000208'), null::timestamptz,
  'member archive and restoration update canonical member state');
select is((select status from public.membership_freezes where id = '00000000-0000-4000-8000-000000000249'), 'resumed',
  'canonical freeze is marked resumed and no longer blocks membership access');
select is((select count(*)::integer from public.sync_operations where operation_id in (
  '00000000-0000-4000-8000-000000000246', '00000000-0000-4000-8000-000000000247')), 2,
  'member archive and restoration each receive canonical receipts');
select is((select last_sequence from public.gym_devices where id = '00000000-0000-4000-8000-000000000204'), 28::bigint,
  'failed canonical operation does not advance device sequence');
select is((select count(*)::integer from public.sync_operations where operation_id = '00000000-0000-4000-8000-000000000245'), 0,
  'failed canonical operation leaves no success receipt');
select is((select count(*)::integer from public.audit_logs where organization_id = '00000000-0000-4000-8000-000000000203'), 28,
  'every successful domain operation has one audit record');
select * from finish();
rollback;
