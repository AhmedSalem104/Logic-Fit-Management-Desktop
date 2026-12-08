begin;

-- Hosted sync must update normalized accounting and membership tables in the
-- same transaction as the idempotency receipt. The receipt trigger below is
-- deliberately the only canonical write path exposed to sync clients.
alter table public.gym_user_roles
  add column can_manage_finance boolean not null default false;

alter table public.subscriptions drop constraint if exists subscriptions_status_check;
alter table public.subscriptions
  add constraint subscriptions_status_check
  check (status in ('active', 'queued', 'cancelled'));

alter table public.audit_logs add column source_actor_id text;

create or replace function public.membership_end_date_inclusive(
  p_start date, p_unit text, p_value integer
)
returns date
language plpgsql immutable strict
set search_path = ''
as $$
begin
  if p_value <= 0 then
    raise exception 'duration must be positive' using errcode = '22023';
  end if;
  if p_unit = 'days' then
    return p_start + (p_value - 1);
  elsif p_unit = 'months' then
    return (p_start + make_interval(months => p_value))::date - 1;
  end if;
  raise exception 'duration unit must be days or months' using errcode = '22023';
end;
$$;

create or replace function public.apply_canonical_sync_operation()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
declare
  v_payload jsonb := new.payload;
  v_next jsonb := new.payload->'next';
  v_type text := new.payload->>'entity_type';
  v_action text := new.payload->>'action';
  v_id uuid := (new.payload->>'entity_id')::uuid;
  v_actor uuid := new.actor_user_id;
  v_source_actor text := new.payload->>'actor_id';
  v_member uuid;
  v_subscription uuid;
  v_payment uuid;
  v_plan public.membership_plans%rowtype;
  v_type_row public.membership_types%rowtype;
  v_price public.plan_prices%rowtype;
  v_amount bigint;
  v_discount bigint;
  v_final bigint;
  v_refunded bigint;
  v_open_balance bigint;
  v_start date;
  v_end date;
  v_restore_end date;
  v_count integer;
  v_eligible boolean;
  v_frozen boolean;
  v_reason text;
begin
  if v_type = 'member' then
    if v_action = 'create' then
      insert into public.members (
        id, organization_id, member_code, name, phone, notes, created_at
      ) values (
        v_id, new.organization_id, v_next->>'member_code', v_next->>'name',
        coalesce(v_next->>'phone', ''), v_next->>'notes',
        coalesce((v_next->>'created_at')::timestamptz, now())
      );
    elsif v_action = 'update' then
      update public.members set name = v_next->>'name', phone = v_next->>'phone',
        notes = v_next->>'notes', row_version = row_version + 1
        where organization_id = new.organization_id and id = v_id;
      if not found then raise exception 'member not found' using errcode = '23503'; end if;
    elsif v_action = 'archive' then
      update public.members set archived_at = (v_next->>'archived_at')::timestamptz,
        row_version = row_version + 1
        where organization_id = new.organization_id and id = v_id;
      if not found then raise exception 'member not found' using errcode = '23503'; end if;
    elsif v_action = 'restore' then
      update public.members set archived_at = null, row_version = row_version + 1
        where organization_id = new.organization_id and id = v_id and archived_at is not null;
      if not found then raise exception 'archived member not found' using errcode = '23503'; end if;
    end if;

  elsif v_type = 'membership_plan' then
    if v_action = 'create' then
      insert into public.membership_plans (
        id, organization_id, code, name_ar, description, duration_months,
        default_price_minor, active, is_active, created_at, updated_at
      ) values (
        v_id, new.organization_id, v_next->>'code', v_next->>'name_ar',
        v_next->>'description', 1, 0, true, true, now(), now()
      );
    elsif v_action = 'update' then
      update public.membership_plans set code = v_next->>'code',
        name_ar = v_next->>'name_ar', description = v_next->>'description',
        updated_at = now()
        where organization_id = new.organization_id and id = v_id and archived_at is null;
      if not found then raise exception 'package not found' using errcode = '23503'; end if;
    elsif v_action in ('activate', 'deactivate') then
      update public.membership_plans set is_active = (v_next->>'is_active')::boolean,
        updated_at = now()
        where organization_id = new.organization_id and id = v_id and archived_at is null;
      if not found then raise exception 'package not found' using errcode = '23503'; end if;
    elsif v_action = 'archive' then
      update public.membership_plans set is_active = false,
        archived_at = (v_next->>'archived_at')::timestamptz, updated_at = now()
        where organization_id = new.organization_id and id = v_id;
      if not found then raise exception 'package not found' using errcode = '23503'; end if;
    elsif v_action = 'delete' then
      delete from public.membership_plans
        where organization_id = new.organization_id and id = v_id;
      if not found then raise exception 'package not found' using errcode = '23503'; end if;
    end if;

  elsif v_type = 'membership_type' then
    if v_action = 'create' then
      insert into public.membership_types (
        id, organization_id, code, name_ar, duration_unit, duration_value
      ) values (
        v_id, new.organization_id, v_next->>'code', v_next->>'name_ar',
        v_next->>'duration_unit', (v_next->>'duration_value')::integer
      );
    elsif v_action = 'update' then
      update public.membership_types set code = v_next->>'code',
        name_ar = v_next->>'name_ar', duration_unit = v_next->>'duration_unit',
        duration_value = (v_next->>'duration_value')::integer,
        updated_at = now()
        where organization_id = new.organization_id and id = v_id and archived_at is null;
      if not found then raise exception 'membership type not found' using errcode = '23503'; end if;
    elsif v_action in ('activate', 'deactivate') then
      update public.membership_types set is_active = (v_next->>'is_active')::boolean,
        updated_at = now()
        where organization_id = new.organization_id and id = v_id and archived_at is null;
      if not found then raise exception 'membership type not found' using errcode = '23503'; end if;
    elsif v_action = 'archive' then
      update public.membership_types set is_active = false,
        archived_at = (v_next->>'archived_at')::timestamptz, updated_at = now()
        where organization_id = new.organization_id and id = v_id;
      if not found then raise exception 'membership type not found' using errcode = '23503'; end if;
    elsif v_action = 'delete' then
      delete from public.membership_types
        where organization_id = new.organization_id and id = v_id;
      if not found then raise exception 'membership type not found' using errcode = '23503'; end if;
    end if;

  elsif v_type = 'plan_price' then
    if v_action = 'create' then
      if not exists (select 1 from public.membership_plans p
          where p.organization_id = new.organization_id and p.id = (v_next->>'plan_id')::uuid
            and p.is_active and p.archived_at is null)
         or not exists (select 1 from public.membership_types t
          where t.organization_id = new.organization_id and t.id = (v_next->>'membership_type_id')::uuid
            and t.is_active and t.archived_at is null) then
        raise exception 'price requires active package and type' using errcode = '23514';
      end if;
      insert into public.plan_prices (
        id, organization_id, plan_id, membership_type_id, price_minor
      ) values (
        v_id, new.organization_id, (v_next->>'plan_id')::uuid,
        (v_next->>'membership_type_id')::uuid, (v_next->>'price_minor')::bigint
      );
    elsif v_action = 'update' then
      if exists (select 1 from public.subscriptions s
          where s.organization_id = new.organization_id and s.plan_price_id = v_id) then
        raise exception 'historical package prices must be archived and replaced' using errcode = '23514';
      end if;
      update public.plan_prices set price_minor = (v_next->>'price_minor')::bigint,
        updated_at = now()
        where organization_id = new.organization_id and id = v_id;
      if not found then raise exception 'price not found' using errcode = '23503'; end if;
    elsif v_action in ('activate', 'deactivate') then
      update public.plan_prices set is_active = (v_next->>'is_active')::boolean,
        updated_at = now()
        where organization_id = new.organization_id and id = v_id;
      if not found then raise exception 'price not found' using errcode = '23503'; end if;
    elsif v_action = 'archive' then
      update public.plan_prices set is_active = false,
        archived_at = (v_next->>'archived_at')::timestamptz, updated_at = now()
        where organization_id = new.organization_id and id = v_id;
      if not found then raise exception 'price not found' using errcode = '23503'; end if;
    elsif v_action = 'delete' then
      delete from public.plan_prices
        where organization_id = new.organization_id and id = v_id;
      if not found then raise exception 'price not found' using errcode = '23503'; end if;
    end if;

  elsif v_type = 'subscription' then
    if v_action = 'create' then
      v_member := (v_next->>'member_id')::uuid;
      select * into v_plan from public.membership_plans p
        where p.organization_id = new.organization_id
          and (v_next->>'plan_id' is null or p.id = (v_next->>'plan_id')::uuid)
          and p.code = v_next->>'plan_code' and p.is_active and p.archived_at is null
        for share;
      if not found then raise exception 'active package not found' using errcode = '23503'; end if;
      select * into v_type_row from public.membership_types t
        where t.organization_id = new.organization_id and t.id = (v_next->>'membership_type_id')::uuid
          and t.code = v_next->>'membership_type_code' and t.is_active and t.archived_at is null
        for share;
      if not found then raise exception 'active membership type not found' using errcode = '23503'; end if;
      select * into v_price from public.plan_prices p
        where p.organization_id = new.organization_id and p.id = (v_next->>'plan_price_id')::uuid
          and p.plan_id = v_plan.id and p.membership_type_id = v_type_row.id
          and p.is_active and p.archived_at is null
        for share;
      if not found then raise exception 'active package price not found' using errcode = '23503'; end if;
      if v_price.price_minor <> (v_next->>'list_price_minor')::bigint
         or v_type_row.duration_unit <> v_next->>'duration_unit'
         or v_type_row.duration_value <> (v_next->>'duration_value')::integer then
        raise exception 'subscription price or duration snapshot does not match catalog' using errcode = '23514';
      end if;
      v_end := public.membership_end_date_inclusive(
        (v_next->>'start_date')::date, v_type_row.duration_unit, v_type_row.duration_value
      );
      if v_end <> (v_next->>'end_date_inclusive')::date then
        raise exception 'subscription end date does not match approved duration rule' using errcode = '23514';
      end if;
      v_amount := v_price.price_minor;
      v_discount := coalesce((v_next->>'discount_value')::bigint, 0);
      if v_discount < 0 then raise exception 'discount cannot be negative' using errcode = '23514'; end if;
      if v_next->>'discount_type' is null or v_discount = 0 then
        v_final := v_amount;
      elsif v_next->>'discount_type' = 'amount' then
        if v_discount > v_amount then raise exception 'discount exceeds package price' using errcode = '23514'; end if;
        v_final := v_amount - v_discount;
      elsif v_next->>'discount_type' = 'percent' then
        if v_discount > 100 then raise exception 'percentage discount exceeds 100' using errcode = '23514'; end if;
        v_final := v_amount - floor(v_amount::numeric * v_discount::numeric / 100)::bigint;
      else
        raise exception 'unsupported discount type' using errcode = '22023';
      end if;
      if v_final <> (v_next->>'final_price_minor')::bigint then
        raise exception 'final price does not match discount calculation' using errcode = '23514';
      end if;
      if not exists (select 1 from public.members m where m.organization_id = new.organization_id
          and m.id = v_member and m.archived_at is null) then
        raise exception 'member unavailable for subscription' using errcode = '23503';
      end if;
      if exists (select 1 from public.subscriptions s where s.organization_id = new.organization_id
          and s.member_id = v_member and s.status <> 'cancelled'
          and daterange(s.start_date, s.end_date_inclusive, '[]') &&
              daterange((v_next->>'start_date')::date, (v_next->>'end_date_inclusive')::date, '[]')) then
        raise exception 'subscription overlaps an existing booking' using errcode = '23514';
      end if;
      insert into public.subscriptions (
        id, organization_id, member_id, plan_id, previous_subscription_id,
        plan_name_snapshot, plan_code_snapshot, plan_price_id, membership_type_id,
        membership_type_name_snapshot, membership_type_code_snapshot,
        duration_unit_snapshot, duration_value_snapshot, start_date, end_date_inclusive,
        original_price_minor, discount_type, discount_value, final_price_minor,
        status, created_at
      ) values (
        v_id, new.organization_id, v_member, v_plan.id,
        nullif(v_next->>'previous_subscription_id', '')::uuid,
        v_plan.name_ar, v_plan.code, v_price.id, v_type_row.id,
        v_type_row.name_ar, v_type_row.code, v_type_row.duration_unit,
        v_type_row.duration_value, (v_next->>'start_date')::date, v_end,
        v_amount, case v_next->>'discount_type' when 'amount' then 'fixed' else v_next->>'discount_type' end,
        v_discount, v_final,
        case when (v_next->>'start_date')::date >
          timezone('Africa/Cairo', coalesce((v_next->>'created_at')::timestamptz, now()))::date
          then 'queued' else 'active' end,
        coalesce((v_next->>'created_at')::timestamptz, now())
      );
    elsif v_action = 'cancel' then
      update public.subscriptions set status = 'cancelled',
        cancelled_effective_at = (v_next->>'effective_at')::timestamptz,
        cancellation_reason = v_next->>'reason', row_version = row_version + 1
        where organization_id = new.organization_id and id = v_id and status <> 'cancelled';
      if not found then raise exception 'subscription cannot be cancelled' using errcode = '23514'; end if;
    elsif v_action = 'restore' then
      select member_id, start_date, end_date_inclusive into v_member, v_start, v_restore_end
        from public.subscriptions where organization_id = new.organization_id and id = v_id and status = 'cancelled';
      if not found then raise exception 'cancelled subscription not found' using errcode = '23503'; end if;
      if exists (select 1 from public.subscriptions s where s.organization_id = new.organization_id
          and s.member_id = v_member and s.id <> v_id and s.status <> 'cancelled'
          and daterange(s.start_date, s.end_date_inclusive, '[]') &&
              daterange(v_start, v_restore_end, '[]')) then
        raise exception 'restoration overlaps another subscription' using errcode = '23514';
      end if;
      update public.subscriptions set status = case when v_start > timezone('Africa/Cairo', now())::date
          then 'queued' else 'active' end,
        cancelled_effective_at = null, cancellation_reason = null, row_version = row_version + 1
        where organization_id = new.organization_id and id = v_id;
    end if;

  elsif v_type = 'payment' then
    if v_action = 'record' then
      v_subscription := (v_next->>'subscription_id')::uuid;
      select greatest(s.final_price_minor
          + coalesce((select sum(a.amount_minor) from public.financial_adjustments a
              where a.organization_id = new.organization_id and a.subscription_id = s.id and a.type = 'charge'), 0)
          - coalesce((select sum(p.amount_minor) from public.payments p
              where p.organization_id = new.organization_id and p.subscription_id = s.id and p.voided_at is null), 0)
          + coalesce((select sum(r.amount_minor) from public.refunds r
              where r.organization_id = new.organization_id and r.subscription_id = s.id), 0)
          - coalesce((select sum(a.amount_minor) from public.financial_adjustments a
              where a.organization_id = new.organization_id and a.subscription_id = s.id and a.type = 'waiver'), 0), 0)
        into v_open_balance from public.subscriptions s
        where s.organization_id = new.organization_id and s.id = v_subscription;
      if v_open_balance is null then
        raise exception 'subscription for payment not found' using errcode = '23503';
      end if;
      if (v_next->>'amount_minor')::bigint > v_open_balance then
        raise exception 'payment exceeds outstanding subscription balance' using errcode = '23514';
      end if;
      insert into public.payments (
        id, organization_id, subscription_id, amount_minor, method, paid_at, recorded_by
      ) values (
        v_id, new.organization_id, v_subscription, (v_next->>'amount_minor')::bigint,
        v_next->>'method', (v_next->>'paid_at')::timestamptz, v_actor
      );
    elsif v_action = 'void' then
      update public.payments set voided_at = (v_next->>'voided_at')::timestamptz,
        void_reason = v_next->>'reason'
        where organization_id = new.organization_id and id = v_id and voided_at is null;
      if not found then raise exception 'payment cannot be voided' using errcode = '23514'; end if;
    elsif v_action = 'replace' then
      v_payment := (v_next->>'voided_payment_id')::uuid;
      update public.payments set voided_at = (v_payload->>'occurred_at')::timestamptz,
        void_reason = v_next->>'reason'
        where organization_id = new.organization_id and id = v_payment and voided_at is null;
      if not found then raise exception 'payment to replace not found' using errcode = '23503'; end if;
      if exists (select 1 from public.refunds r where r.organization_id = new.organization_id and r.payment_id = v_payment) then
        raise exception 'refunded payment cannot be replaced' using errcode = '23514';
      end if;
      select greatest(s.final_price_minor
          + coalesce((select sum(a.amount_minor) from public.financial_adjustments a
              where a.organization_id = new.organization_id and a.subscription_id = s.id and a.type = 'charge'), 0)
          - coalesce((select sum(p.amount_minor) from public.payments p
              where p.organization_id = new.organization_id and p.subscription_id = s.id and p.voided_at is null), 0)
          + coalesce((select sum(r.amount_minor) from public.refunds r
              where r.organization_id = new.organization_id and r.subscription_id = s.id), 0)
          - coalesce((select sum(a.amount_minor) from public.financial_adjustments a
              where a.organization_id = new.organization_id and a.subscription_id = s.id and a.type = 'waiver'), 0), 0)
        into v_open_balance from public.subscriptions s
        where s.organization_id = new.organization_id and s.id = (v_next->>'subscription_id')::uuid;
      if v_open_balance is null or (v_next->>'amount_minor')::bigint > v_open_balance then
        raise exception 'replacement payment exceeds outstanding subscription balance' using errcode = '23514';
      end if;
      insert into public.payments (
        id, organization_id, subscription_id, amount_minor, method, paid_at, recorded_by
      ) values (
        v_id, new.organization_id, (v_next->>'subscription_id')::uuid,
        (v_next->>'amount_minor')::bigint, v_next->>'method',
        (v_next->>'paid_at')::timestamptz, v_actor
      );
    end if;

  elsif v_type = 'refund' and v_action = 'refund' then
    v_payment := (v_next->>'payment_id')::uuid;
    v_subscription := (v_next->>'subscription_id')::uuid;
    v_amount := (v_next->>'amount_minor')::bigint;
    if not exists (select 1 from public.payments p where p.organization_id = new.organization_id
        and p.id = v_payment and p.subscription_id = v_subscription and p.voided_at is null) then
      raise exception 'refund receipt not found or voided' using errcode = '23503';
    end if;
    select coalesce(sum(r.amount_minor), 0) into v_refunded from public.refunds r
      where r.organization_id = new.organization_id and r.payment_id = v_payment;
    select amount_minor into v_discount from public.payments p
      where p.organization_id = new.organization_id and p.id = v_payment for update;
    if v_refunded + v_amount > v_discount then
      raise exception 'refund exceeds unrefunded receipt balance' using errcode = '23514';
    end if;
    insert into public.refunds (
      id, organization_id, payment_id, subscription_id, amount_minor, method,
      refunded_at, reason, recorded_by
    ) values (
      v_id, new.organization_id, v_payment, v_subscription, v_amount,
      v_next->>'method', coalesce((v_next->>'refunded_at')::timestamptz, (v_payload->>'occurred_at')::timestamptz),
      v_next->>'reason', v_actor
    );

  elsif v_type in ('adjustment', 'financial_adjustment') and v_action = 'adjust' then
    insert into public.financial_adjustments (
      id, organization_id, subscription_id, type, amount_minor, reason, actor_id, created_at
    ) values (
      v_id, new.organization_id, (v_next->>'subscription_id')::uuid,
      v_next->>'type', (v_next->>'amount_minor')::bigint,
      v_next->>'reason', v_actor, (v_payload->>'occurred_at')::timestamptz
    );

  elsif v_type in ('freeze', 'membership_freeze') then
    if v_action = 'create' then
      v_member := (v_next->>'member_id')::uuid;
      v_subscription := (v_next->>'subscription_id')::uuid;
      select count(*) into v_count from public.membership_freezes f
        where f.organization_id = new.organization_id and f.member_id = v_member and f.status <> 'cancelled';
      if v_count >= 3 then raise exception 'lifetime freeze allowance exhausted' using errcode = '23514'; end if;
      if exists (select 1 from public.membership_freezes f where f.organization_id = new.organization_id
          and f.member_id = v_member and f.status <> 'cancelled'
          and daterange(f.start_date, f.end_date, '[]') &&
              daterange((v_next->>'start_date')::date, (v_next->>'end_date')::date, '[]')) then
        raise exception 'freeze overlaps an existing freeze' using errcode = '23514';
      end if;
      if not exists (select 1 from public.subscriptions s where s.organization_id = new.organization_id
          and s.id = v_subscription and s.member_id = v_member and s.status = 'active'
          and (v_payload->>'occurred_at')::timestamptz::date between s.start_date and s.end_date_inclusive
          and (v_next->>'start_date')::date >= s.start_date
          and (v_next->>'end_date')::date <= s.end_date_inclusive) then
        raise exception 'freeze is outside an active subscription' using errcode = '23514';
      end if;
      insert into public.membership_freezes (
        id, organization_id, member_id, subscription_id, start_date, end_date,
        created_by, created_at
      ) values (
        v_id, new.organization_id, v_member, v_subscription,
        (v_next->>'start_date')::date, (v_next->>'end_date')::date,
        v_actor, (v_payload->>'occurred_at')::timestamptz
      );
    elsif v_action = 'cancel' then
      update public.membership_freezes set status = 'cancelled',
        cancelled_by = v_actor, cancelled_at = (v_next->>'cancelled_at')::timestamptz,
        cancel_reason = v_next->>'reason'
        where organization_id = new.organization_id and id = v_id and status <> 'cancelled';
      if not found then raise exception 'freeze not found or already cancelled' using errcode = '23514'; end if;
    end if;

  elsif v_type in ('attendance', 'attendance_visit') then
    if v_action = 'check_in' then
      v_member := (v_next->>'member_id')::uuid;
      v_subscription := nullif(v_next->>'subscription_id', '')::uuid;
      v_reason := v_next->>'override_reason_code';
      select exists (select 1 from public.subscriptions s
          where s.organization_id = new.organization_id and s.member_id = v_member
            and (s.status <> 'cancelled' or s.cancelled_effective_at > (v_next->>'check_in_at')::timestamptz)
            and (v_next->>'business_date')::date between s.start_date and s.end_date_inclusive)
        and not exists (select 1 from public.membership_freezes f
          where f.organization_id = new.organization_id and f.member_id = v_member and f.status = 'active'
            and daterange(f.start_date, f.end_date, '[]') @> (v_next->>'business_date')::date)
        into v_eligible;
      if not v_eligible and (v_reason is null or not exists (
        select 1 from public.attendance_override_reasons r where r.organization_id = new.organization_id
          and r.code = v_reason and r.enabled)) then
        raise exception 'ineligible check-in requires an enabled predefined reason' using errcode = '23514';
      end if;
      if v_eligible and v_reason is not null then
        raise exception 'override reason is only valid for ineligible members' using errcode = '23514';
      end if;
      insert into public.attendance_visits (
        id, organization_id, member_id, subscription_id, business_date,
        check_in_at, auto_checkout_due_at, staff_id, override_reason_code,
        override_eligibility_snapshot
      ) values (
        v_id, new.organization_id, v_member, v_subscription,
        (v_next->>'business_date')::date, (v_next->>'check_in_at')::timestamptz,
        (v_next->>'auto_checkout_due_at')::timestamptz, v_actor, v_reason,
        v_next->>'eligibility_snapshot'
      );
    elsif v_action in ('checkout', 'auto_checkout') then
      update public.attendance_visits set check_out_at = (v_next->>'check_out_at')::timestamptz,
        checkout_type = v_next->>'checkout_type'
        where organization_id = new.organization_id and id = v_id and check_out_at is null
          and (v_next->>'check_out_at')::timestamptz >= check_in_at
          and (v_next->>'check_out_at')::timestamptz <= auto_checkout_due_at;
      if not found then raise exception 'visit is closed, missing or checkout invalid' using errcode = '23514'; end if;
    end if;
  end if;

  insert into public.audit_logs (
    organization_id, actor_id, source_actor_id, action, entity_type,
    entity_id, prior_state, next_state, at
  ) values (
    new.organization_id, v_actor, v_source_actor, v_action, v_type, v_id,
    v_payload->'prior', v_next, coalesce((v_payload->>'occurred_at')::timestamptz, now())
  );
  return new;
end;
$$;

revoke all on function public.membership_end_date_inclusive(date, text, integer)
  from public, anon, authenticated;
revoke all on function public.apply_canonical_sync_operation()
  from public, anon, authenticated;
create trigger sync_operations_apply_canonical
  after insert on public.sync_operations
  for each row execute function public.apply_canonical_sync_operation();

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
    (v_entity_type = 'member' and v_action in ('create', 'update', 'archive', 'restore')) or
    (v_entity_type = 'subscription' and v_action in ('create', 'cancel', 'restore')) or
    (v_entity_type = 'payment' and v_action in ('record', 'void', 'replace')) or
    (v_entity_type = 'refund' and v_action = 'refund') or
    (v_entity_type in ('adjustment', 'financial_adjustment') and v_action = 'adjust') or
    (v_entity_type in ('freeze', 'membership_freeze') and v_action in ('create', 'cancel')) or
    (v_entity_type in ('attendance', 'attendance_visit') and v_action in ('check_in', 'checkout', 'auto_checkout')) or
    (v_entity_type = 'membership_plan' and v_action in ('create', 'update', 'activate', 'deactivate', 'archive', 'delete')) or
    (v_entity_type = 'membership_type' and v_action in ('create', 'update', 'activate', 'deactivate', 'archive', 'delete')) or
    (v_entity_type = 'plan_price' and v_action in ('create', 'update', 'activate', 'deactivate', 'archive', 'delete'))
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
  if (
    v_entity_type in ('financial_adjustment', 'adjustment', 'membership_freeze', 'freeze', 'membership_plan', 'membership_type', 'plan_price') or
    (v_entity_type = 'member' and v_action in ('update', 'archive', 'restore')) or
    (v_entity_type = 'subscription' and v_action in ('cancel', 'restore')) or
    (v_entity_type = 'payment' and v_action in ('record', 'void', 'replace')) or
    v_entity_type = 'refund' or
    (v_entity_type = 'subscription' and v_action = 'create' and coalesce((v_payload->'next'->>'discount_value')::bigint, 0) > 0) or
    (v_entity_type in ('attendance', 'attendance_visit') and v_action = 'check_in' and v_payload->'next'->>'override_reason_code' is not null)
  ) and not exists (
    select 1 from public.gym_user_roles r
    where r.organization_id = v_device.organization_id and r.user_id = v_user_id
      and r.enabled and (r.role = 'owner'::public.gym_role or r.can_manage_finance)
  ) then
    raise exception 'finance permission required for this operation'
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

  if (v_entity_type = 'payment' and v_action in ('record', 'replace')) or
     (v_entity_type = 'refund' and v_action = 'refund') or
     (v_entity_type in ('adjustment', 'financial_adjustment') and v_action = 'adjust') then
    if coalesce((v_payload->'next'->>'amount_minor')::bigint, 0) < 1 then
      raise exception 'money amount must be positive' using errcode = '22023';
    end if;
    if ((v_entity_type = 'payment' and v_action in ('record', 'replace')) or
        (v_entity_type = 'refund' and v_action = 'refund')) and (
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
  if v_entity_type in ('freeze', 'membership_freeze') and v_action = 'create' then
    select count(*) into v_freeze_count from public.owner_read_model p
      where p.organization_id = v_device.organization_id
        and p.entity_type in ('freeze', 'membership_freeze')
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
        and p.entity_type in ('freeze', 'membership_freeze')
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
  if v_entity_type in ('attendance', 'attendance_visit') and v_action = 'check_in' then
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
comment on function public.apply_sync_operation(uuid, bigint, integer, text, text)
  is 'Authenticated ordered sync; receipts and normalized canonical state commit atomically, with server authorization and idempotency.';

commit;
