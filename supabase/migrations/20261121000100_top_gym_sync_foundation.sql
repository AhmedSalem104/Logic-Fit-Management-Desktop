create extension if not exists pgcrypto with schema extensions;

create type public.gym_role as enum ('owner', 'staff_sync');

create table public.gym_organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(trim(name)) between 1 and 180),
  created_at timestamptz not null default now()
);

create table public.gym_user_roles (
  organization_id uuid not null references public.gym_organizations(id),
  user_id uuid not null references auth.users(id) on delete cascade,
  role public.gym_role not null,
  enabled boolean not null default true,
  created_at timestamptz not null default now(),
  primary key (organization_id, user_id)
);

create table public.gym_devices (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.gym_organizations(id),
  user_id uuid not null references auth.users(id),
  enabled boolean not null default true,
  last_sequence bigint not null default 0 check (last_sequence >= 0),
  created_at timestamptz not null default now(),
  unique (organization_id, user_id)
);

create table public.members (
  id uuid primary key,
  organization_id uuid not null references public.gym_organizations(id),
  member_code text not null,
  name text not null check (length(trim(name)) between 1 and 180),
  phone text not null default '',
  notes text,
  created_at timestamptz not null,
  archived_at timestamptz,
  row_version integer not null default 1 check (row_version > 0),
  unique (organization_id, member_code)
);

create table public.membership_plans (
  id uuid primary key,
  organization_id uuid not null references public.gym_organizations(id),
  code text not null,
  name_ar text not null,
  duration_months integer not null default 1 check (duration_months > 0),
  default_price_minor bigint not null check (default_price_minor >= 0),
  active boolean not null default true,
  unique (organization_id, code)
);

create table public.subscriptions (
  id uuid primary key,
  organization_id uuid not null references public.gym_organizations(id),
  member_id uuid not null references public.members(id),
  plan_id uuid not null references public.membership_plans(id),
  previous_subscription_id uuid references public.subscriptions(id),
  plan_name_snapshot text not null,
  plan_code_snapshot text not null,
  start_date date not null,
  end_date_inclusive date not null,
  original_price_minor bigint not null check (original_price_minor >= 0),
  discount_type text check (discount_type in ('fixed', 'percent') or discount_type is null),
  discount_value bigint not null default 0 check (discount_value >= 0),
  final_price_minor bigint not null check (final_price_minor >= 0),
  status text not null default 'active' check (status in ('active', 'cancelled')),
  cancelled_effective_at timestamptz,
  cancellation_reason text,
  created_at timestamptz not null,
  row_version integer not null default 1 check (row_version > 0),
  check (end_date_inclusive >= start_date),
  check (final_price_minor <= original_price_minor)
);

create table public.payments (
  id uuid primary key,
  organization_id uuid not null references public.gym_organizations(id),
  subscription_id uuid not null references public.subscriptions(id),
  amount_minor bigint not null check (amount_minor > 0),
  method text not null check (method in ('cash', 'transfer')),
  paid_at timestamptz not null,
  recorded_by uuid not null references auth.users(id),
  voided_at timestamptz,
  void_reason text
);

create table public.refunds (
  id uuid primary key,
  organization_id uuid not null references public.gym_organizations(id),
  payment_id uuid not null references public.payments(id),
  subscription_id uuid not null references public.subscriptions(id),
  amount_minor bigint not null check (amount_minor > 0),
  method text not null check (method in ('cash', 'transfer')),
  refunded_at timestamptz not null,
  reason text not null,
  recorded_by uuid not null references auth.users(id)
);

create table public.financial_adjustments (
  id uuid primary key,
  organization_id uuid not null references public.gym_organizations(id),
  subscription_id uuid not null references public.subscriptions(id),
  type text not null check (type in ('waiver', 'charge')),
  amount_minor bigint not null check (amount_minor > 0),
  reason text not null,
  actor_id uuid not null references auth.users(id),
  created_at timestamptz not null
);

create table public.membership_freezes (
  id uuid primary key,
  organization_id uuid not null references public.gym_organizations(id),
  member_id uuid not null references public.members(id),
  subscription_id uuid not null references public.subscriptions(id),
  start_date date not null,
  end_date date not null,
  status text not null default 'active' check (status in ('active', 'cancelled')),
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null,
  cancelled_by uuid references auth.users(id),
  cancel_reason text,
  cancelled_at timestamptz,
  check (end_date >= start_date)
);

create table public.attendance_visits (
  id uuid primary key,
  organization_id uuid not null references public.gym_organizations(id),
  member_id uuid not null references public.members(id),
  subscription_id uuid references public.subscriptions(id),
  business_date date not null,
  check_in_at timestamptz not null,
  auto_checkout_due_at timestamptz not null,
  check_out_at timestamptz,
  checkout_type text check (checkout_type in ('manual', 'auto_estimated') or checkout_type is null),
  staff_id uuid not null references auth.users(id),
  override_reason_code text,
  override_eligibility_snapshot text,
  unique (organization_id, member_id, business_date),
  check (auto_checkout_due_at = check_in_at + interval '60 minutes')
);

create table public.attendance_override_reasons (
  organization_id uuid not null references public.gym_organizations(id),
  code text not null,
  label_ar text not null,
  enabled boolean not null default false,
  sort_order integer not null default 0,
  primary key (organization_id, code)
);

create table public.audit_logs (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.gym_organizations(id),
  actor_id uuid not null references auth.users(id),
  action text not null,
  entity_type text not null,
  entity_id uuid not null,
  prior_state jsonb,
  next_state jsonb not null,
  at timestamptz not null default now()
);

-- Append-only receipt ledger. Local SQLite remains authoritative for offline
-- writes; this table makes remote delivery idempotent and replay-auditable.
create table public.sync_operations (
  operation_id uuid primary key,
  organization_id uuid not null references public.gym_organizations(id),
  device_id uuid not null references public.gym_devices(id),
  sequence bigint not null check (sequence > 0),
  payload_version integer not null check (payload_version = 1),
  payload_hash text not null check (payload_hash ~ '^[0-9a-f]{64}$'),
  payload jsonb not null check (jsonb_typeof(payload) = 'object'),
  actor_user_id uuid not null references auth.users(id),
  applied_at timestamptz not null default now(),
  unique (device_id, sequence)
);

-- A compact owner-facing read model. The server derives its identity and scope;
-- mobile owners can read but cannot mutate this table.
create table public.owner_read_model (
  organization_id uuid not null references public.gym_organizations(id),
  entity_type text not null,
  entity_id uuid not null,
  state jsonb not null check (jsonb_typeof(state) = 'object'),
  row_version bigint not null default 1,
  updated_at timestamptz not null default now(),
  primary key (organization_id, entity_type, entity_id)
);

create index sync_operations_org_applied_idx
  on public.sync_operations (organization_id, applied_at desc);
create index owner_read_model_org_type_idx
  on public.owner_read_model (organization_id, entity_type);
create unique index owner_read_model_one_visit_per_day_idx
  on public.owner_read_model (
    organization_id, (state->>'member_id'), (state->>'business_date')
  ) where entity_type = 'attendance';

create or replace function public.is_gym_owner(p_organization_id uuid)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.gym_user_roles r
    where r.organization_id = p_organization_id
      and r.user_id = (select auth.uid())
      and r.role = 'owner'::public.gym_role
      and r.enabled
  );
$$;

do $$
declare
  v_table text;
begin
  foreach v_table in array array[
    'members', 'membership_plans', 'subscriptions', 'payments', 'refunds',
    'financial_adjustments', 'membership_freezes', 'attendance_visits',
    'attendance_override_reasons', 'audit_logs'
  ] loop
    execute format('alter table public.%I enable row level security', v_table);
    execute format(
      'create policy owner_reads_%I on public.%I for select to authenticated using (public.is_gym_owner(organization_id))',
      v_table, v_table
    );
    execute format('revoke all on public.%I from anon, authenticated', v_table);
    execute format('grant select on public.%I to authenticated', v_table);
  end loop;
end;
$$;

revoke all on function public.is_gym_owner(uuid) from public, anon;
grant execute on function public.is_gym_owner(uuid) to authenticated;

alter table public.gym_organizations enable row level security;
alter table public.gym_user_roles enable row level security;
alter table public.gym_devices enable row level security;
alter table public.sync_operations enable row level security;
alter table public.owner_read_model enable row level security;

create policy owner_reads_organization on public.gym_organizations
  for select to authenticated using (public.is_gym_owner(id));
create policy owner_reads_user_roles on public.gym_user_roles
  for select to authenticated using (public.is_gym_owner(organization_id));
create policy owner_reads_devices on public.gym_devices
  for select to authenticated using (public.is_gym_owner(organization_id));
create policy owner_reads_sync_receipts on public.sync_operations
  for select to authenticated using (public.is_gym_owner(organization_id));
create policy owner_reads_projection on public.owner_read_model
  for select to authenticated using (public.is_gym_owner(organization_id));

revoke all on public.gym_organizations, public.gym_user_roles,
  public.gym_devices, public.sync_operations, public.owner_read_model
  from anon, authenticated;
grant select on public.gym_organizations, public.gym_user_roles,
  public.gym_devices, public.sync_operations, public.owner_read_model
  to authenticated;

create or replace function public.apply_sync_operation(
  p_operation_id uuid,
  p_sequence bigint,
  p_payload_version integer,
  p_payload_json text,
  p_payload_hash text
)
returns jsonb
language plpgsql security definer
set search_path = ''
as $$
declare
  v_user_id uuid := (select auth.uid());
  v_device public.gym_devices%rowtype;
  v_payload jsonb;
  v_entity_type text;
  v_entity_id uuid;
  v_action text;
  v_existing public.sync_operations%rowtype;
  v_payment_id uuid;
  v_payment_minor bigint;
  v_refunded_minor bigint;
  v_freeze_count integer;
  v_subscription_state jsonb;
begin
  if v_user_id is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  if p_payload_version <> 1 or p_sequence <= 0 or
     p_payload_hash !~ '^[0-9a-f]{64}$' then
    raise exception 'invalid operation envelope' using errcode = '22023';
  end if;
  if encode(extensions.digest(convert_to(p_payload_json, 'UTF8'), 'sha256'), 'hex')
      <> p_payload_hash then
    raise exception 'payload hash mismatch' using errcode = '22000';
  end if;
  begin
    v_payload := p_payload_json::jsonb;
  exception when others then
    raise exception 'invalid payload JSON' using errcode = '22023';
  end;
  if v_payload->>'operation_id' is distinct from p_operation_id::text or
     jsonb_typeof(v_payload->'next') is distinct from 'object' or
     v_payload->>'entity_id' is null or
     v_payload->>'entity_type' is null or
     v_payload->>'action' is null then
    raise exception 'invalid operation payload' using errcode = '22023';
  end if;
  v_entity_type := v_payload->>'entity_type';
  v_action := v_payload->>'action';
  begin
    v_entity_id := (v_payload->>'entity_id')::uuid;
  exception when others then
    raise exception 'invalid entity identifier' using errcode = '22023';
  end;
  if not (
    (v_entity_type = 'member' and v_action in ('create', 'update', 'archive')) or
    (v_entity_type = 'subscription' and v_action in ('create', 'cancel', 'restore')) or
    (v_entity_type = 'payment' and v_action in ('record', 'void', 'replace')) or
    (v_entity_type = 'refund' and v_action = 'refund') or
    (v_entity_type = 'adjustment' and v_action = 'adjust') or
    (v_entity_type = 'freeze' and v_action in ('create', 'cancel')) or
    (v_entity_type = 'attendance' and v_action in ('check_in', 'checkout', 'auto_checkout'))
  ) then
    raise exception 'operation type not allowed' using errcode = '22023';
  end if;

  select d.* into v_device from public.gym_devices d
    join public.gym_user_roles r
      on r.organization_id = d.organization_id and r.user_id = d.user_id
    where d.user_id = v_user_id and d.enabled and r.enabled
      and r.role = 'staff_sync'::public.gym_role
    for update of d;
  if not found then
    raise exception 'no enabled sync device assigned to this user'
      using errcode = '42501';
  end if;
  select * into v_existing from public.sync_operations
    where operation_id = p_operation_id;
  if found then
    if v_existing.payload_hash <> p_payload_hash or
       v_existing.sequence <> p_sequence then
      raise exception 'operation id reused with different content or sequence'
        using errcode = '22000';
    end if;
    if v_existing.device_id <> v_device.id then
      raise exception 'operation belongs to a different device'
        using errcode = '42501';
    end if;
    return jsonb_build_object('status', 'accepted', 'duplicate', true);
  end if;

  if v_entity_type in ('payment', 'refund', 'adjustment') then
    if coalesce((v_payload->'next'->>'amount_minor')::bigint, 0) < 1 then
      raise exception 'money amount must be positive' using errcode = '22023';
    end if;
    if v_entity_type in ('payment', 'refund') and (
       v_payload->'next'->>'method' is null or
       v_payload->'next'->>'method' not in ('cash', 'transfer')) then
      raise exception 'payment method not allowed' using errcode = '22023';
    end if;
  end if;
  if v_entity_type = 'subscription' and v_action = 'create' then
    if coalesce((v_payload->'next'->>'final_price_minor')::bigint, -1) < 0 or
       (v_payload->'next'->>'final_price_minor')::bigint >
         coalesce((v_payload->'next'->>'list_price_minor')::bigint, -1) or
       (v_payload->'next'->>'end_date_inclusive')::date <
         (v_payload->'next'->>'start_date')::date then
      raise exception 'subscription price or dates are invalid' using errcode = '22023';
    end if;
  end if;
  if v_entity_type = 'refund' then
    begin
      v_payment_id := (v_payload->'next'->>'payment_id')::uuid;
    exception when others then
      raise exception 'refund must reference a valid payment' using errcode = '22023';
    end;
    select (o.payload->'next'->>'amount_minor')::bigint into v_payment_minor
      from public.sync_operations o
      where o.organization_id = v_device.organization_id
        and o.payload->>'entity_type' = 'payment'
        and o.payload->>'action' in ('record', 'replace')
        and o.payload->>'entity_id' = v_payment_id::text
      order by o.sequence desc limit 1 for update;
    if v_payment_minor is null or exists (
      select 1 from public.sync_operations o
      where o.organization_id = v_device.organization_id
        and o.payload->>'entity_type' = 'payment'
        and o.payload->>'action' = 'void'
        and o.payload->>'entity_id' = v_payment_id::text
    ) then
      raise exception 'refund payment is missing or voided' using errcode = '22023';
    end if;
    select coalesce(sum((o.payload->'next'->>'amount_minor')::bigint), 0)
      into v_refunded_minor from public.sync_operations o
      where o.organization_id = v_device.organization_id
        and o.payload->>'entity_type' = 'refund'
        and o.payload->>'action' = 'refund'
        and o.payload->'next'->>'payment_id' = v_payment_id::text;
    if v_refunded_minor + (v_payload->'next'->>'amount_minor')::bigint > v_payment_minor then
      raise exception 'refund total exceeds eligible payment' using errcode = '22023';
    end if;
  end if;
  if v_entity_type = 'payment' and v_action in ('void', 'replace') then
    begin
      v_payment_id := case when v_action = 'void' then v_entity_id
        else (v_payload->'next'->>'voided_payment_id')::uuid end;
    exception when others then
      raise exception 'payment correction must reference a valid payment'
        using errcode = '22023';
    end;
    select (o.payload->'next'->>'amount_minor')::bigint into v_payment_minor
      from public.sync_operations o
      where o.organization_id = v_device.organization_id
        and o.payload->>'entity_type' = 'payment'
        and o.payload->>'action' in ('record', 'replace')
        and o.payload->>'entity_id' = v_payment_id::text
      order by o.sequence desc limit 1 for update;
    if v_payment_minor is null then
      raise exception 'payment to correct was not found' using errcode = '22023';
    end if;
    select coalesce(sum((o.payload->'next'->>'amount_minor')::bigint), 0)
      into v_refunded_minor from public.sync_operations o
      where o.organization_id = v_device.organization_id
        and o.payload->>'entity_type' = 'refund'
        and o.payload->>'action' = 'refund'
        and o.payload->'next'->>'payment_id' = v_payment_id::text;
    if v_refunded_minor > 0 then
      raise exception 'a refunded payment cannot be voided or replaced'
        using errcode = '22023';
    end if;
  end if;
  if v_entity_type = 'freeze' and v_action = 'create' then
    select count(*) into v_freeze_count from public.owner_read_model p
      where p.organization_id = v_device.organization_id
        and p.entity_type = 'freeze'
        and p.state->>'member_id' = v_payload->'next'->>'member_id'
        and coalesce(p.state->>'status', 'active') <> 'cancelled';
    if v_freeze_count >= 3 then
      raise exception 'member has used all lifetime freeze opportunities'
        using errcode = '22023';
    end if;
    if (v_payload->'next'->>'start_date')::date >
       timezone('Africa/Cairo', now())::date then
      raise exception 'future freezes are not allowed' using errcode = '22023';
    end if;
    select p.state into v_subscription_state from public.owner_read_model p
      where p.organization_id = v_device.organization_id
        and p.entity_type = 'subscription'
        and p.entity_id = (v_payload->'next'->>'subscription_id')::uuid;
    if v_subscription_state is null or
       v_subscription_state->>'status' = 'cancelled' or
       timezone('Africa/Cairo', now())::date not between
         (v_subscription_state->>'start_date')::date and
         (v_subscription_state->>'end_date_inclusive')::date or
       (v_payload->'next'->>'start_date')::date <
         (v_subscription_state->>'start_date')::date or
       (v_payload->'next'->>'end_date')::date >
         (v_subscription_state->>'end_date_inclusive')::date then
      raise exception 'freeze requires an active subscription and valid dates'
        using errcode = '22023';
    end if;
    if exists (
      select 1 from public.owner_read_model p
      where p.organization_id = v_device.organization_id
        and p.entity_type = 'freeze'
        and p.state->>'member_id' = v_payload->'next'->>'member_id'
        and coalesce(p.state->>'status', 'active') <> 'cancelled'
        and daterange((p.state->>'start_date')::date,
                      (p.state->>'end_date')::date, '[]') &&
            daterange((v_payload->'next'->>'start_date')::date,
                      (v_payload->'next'->>'end_date')::date, '[]')
    ) then
      raise exception 'freeze period overlaps an existing freeze'
        using errcode = '22023';
    end if;
  end if;
  if v_entity_type = 'attendance' and v_action = 'check_in' then
    if (v_payload->'next'->>'auto_checkout_due_at')::timestamptz <>
       (v_payload->'next'->>'check_in_at')::timestamptz + interval '60 minutes' then
      raise exception 'automatic checkout must be exactly 60 minutes after check-in'
        using errcode = '22023';
    end if;
    if v_payload->'next'->>'eligibility_snapshot' is not null and not exists (
      select 1 from public.attendance_override_reasons r
      where r.organization_id = v_device.organization_id
        and r.code = v_payload->'next'->>'override_reason_code' and r.enabled
    ) then
      raise exception 'attendance override requires an enabled predefined reason'
        using errcode = '22023';
    end if;
  end if;

  if p_sequence <> v_device.last_sequence + 1 then
    raise exception 'out of order operation sequence' using errcode = '22000';
  end if;

  insert into public.sync_operations (
    operation_id, organization_id, device_id, sequence, payload_version,
    payload_hash, payload, actor_user_id
  ) values (
    p_operation_id, v_device.organization_id, v_device.id, p_sequence,
    p_payload_version, p_payload_hash, v_payload, v_user_id
  );
  insert into public.owner_read_model (
    organization_id, entity_type, entity_id, state, row_version
  ) values (
    v_device.organization_id, v_entity_type, v_entity_id, v_payload->'next', 1
  ) on conflict (organization_id, entity_type, entity_id) do update set
    state = public.owner_read_model.state || excluded.state,
    row_version = public.owner_read_model.row_version + 1,
    updated_at = now();
  update public.gym_devices set last_sequence = p_sequence where id = v_device.id;
  return jsonb_build_object('status', 'accepted', 'duplicate', false);
end;
$$;

revoke all on function public.apply_sync_operation(uuid, bigint, integer, text, text)
  from public, anon;
grant execute on function public.apply_sync_operation(uuid, bigint, integer, text, text)
  to authenticated;

-- No direct write surface is granted to either anonymous or authenticated users.
comment on function public.apply_sync_operation(uuid, bigint, integer, text, text)
  is 'One-way authenticated device sync; validates envelope, digest, assignment, ordering and idempotency before recording an owner projection.';

