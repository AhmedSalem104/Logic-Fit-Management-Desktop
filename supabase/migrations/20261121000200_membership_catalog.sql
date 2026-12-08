begin;

-- Expand the original package table without removing legacy columns or rows.
alter table public.membership_plans
  add column description text,
  add column is_active boolean not null default true,
  add column created_at timestamptz not null default now(),
  add column updated_at timestamptz not null default now(),
  add column archived_at timestamptz;
update public.membership_plans set is_active = active;
alter table public.membership_plans
  add constraint membership_plans_org_id_key unique (organization_id, id);

create or replace function public.sync_legacy_package_active_flag()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.is_active is distinct from old.is_active then
    new.active := new.is_active;
  elsif new.active is distinct from old.active then
    new.is_active := new.active;
  end if;
  return new;
end;
$$;
create trigger membership_plans_sync_active_flag
  before update of active, is_active on public.membership_plans
  for each row execute function public.sync_legacy_package_active_flag();

create table public.membership_types (
  id uuid primary key,
  organization_id uuid not null references public.gym_organizations(id),
  code text not null,
  name_ar text not null check (length(trim(name_ar)) between 1 and 120),
  duration_unit text not null check (duration_unit in ('days', 'months')),
  duration_value integer not null check (duration_value > 0),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  archived_at timestamptz,
  unique (organization_id, code),
  unique (organization_id, id)
);

create table public.plan_prices (
  id uuid primary key,
  organization_id uuid not null references public.gym_organizations(id),
  plan_id uuid not null,
  membership_type_id uuid not null,
  price_minor bigint not null check (price_minor >= 0),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  archived_at timestamptz,
  unique (organization_id, id),
  foreign key (organization_id, plan_id)
    references public.membership_plans(organization_id, id),
  foreign key (organization_id, membership_type_id)
    references public.membership_types(organization_id, id)
);
create unique index plan_prices_one_active_pair
  on public.plan_prices (organization_id, plan_id, membership_type_id)
  where is_active and archived_at is null;
create index plan_prices_org_catalog_idx
  on public.plan_prices (organization_id, plan_id, membership_type_id);

-- Nullable references preserve old records for which the legacy catalog had
-- no independent price/type identity. New operations must provide snapshots.
alter table public.subscriptions
  add column plan_price_id uuid,
  add column membership_type_id uuid,
  add column membership_type_name_snapshot text,
  add column membership_type_code_snapshot text,
  add column duration_unit_snapshot text,
  add column duration_value_snapshot integer,
  add constraint subscriptions_catalog_price_fk
    foreign key (organization_id, plan_price_id)
    references public.plan_prices(organization_id, id),
  add constraint subscriptions_catalog_type_fk
    foreign key (organization_id, membership_type_id)
    references public.membership_types(organization_id, id),
  add constraint subscriptions_duration_snapshot_check
    check (duration_value_snapshot is null or
      (duration_unit_snapshot in ('days', 'months') and duration_value_snapshot > 0));

create or replace function public.validate_active_plan_price()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.is_active and new.archived_at is null and (
    not exists (
      select 1 from public.membership_plans p
      where p.organization_id = new.organization_id
        and p.id = new.plan_id and p.is_active and p.archived_at is null
    ) or not exists (
      select 1 from public.membership_types t
      where t.organization_id = new.organization_id
        and t.id = new.membership_type_id and t.is_active and t.archived_at is null
    )
  ) then
    raise exception 'active price requires an active package and membership type'
      using errcode = '23514';
  end if;
  return new;
end;
$$;
create trigger plan_prices_validate_active_catalog
  before insert or update of organization_id, plan_id, membership_type_id,
    is_active, archived_at on public.plan_prices
  for each row execute function public.validate_active_plan_price();

create or replace function public.prevent_subscription_snapshot_rewrite()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if row(new.plan_name_snapshot, new.plan_code_snapshot, new.plan_price_id,
         new.membership_type_id, new.membership_type_name_snapshot,
         new.membership_type_code_snapshot, new.duration_unit_snapshot,
         new.duration_value_snapshot, new.start_date, new.end_date_inclusive,
         new.original_price_minor, new.discount_type, new.discount_value,
         new.final_price_minor)
     is distinct from
     row(old.plan_name_snapshot, old.plan_code_snapshot, old.plan_price_id,
         old.membership_type_id, old.membership_type_name_snapshot,
         old.membership_type_code_snapshot, old.duration_unit_snapshot,
         old.duration_value_snapshot, old.start_date, old.end_date_inclusive,
         old.original_price_minor, old.discount_type, old.discount_value,
         old.final_price_minor) then
    raise exception 'purchased subscription snapshots are immutable'
      using errcode = '23514';
  end if;
  return new;
end;
$$;
create trigger subscriptions_snapshot_immutable
  before update on public.subscriptions
  for each row execute function public.prevent_subscription_snapshot_rewrite();

alter table public.membership_types enable row level security;
alter table public.plan_prices enable row level security;
create policy owner_reads_membership_types on public.membership_types
  for select to authenticated using (public.is_gym_owner(organization_id));
create policy owner_reads_plan_prices on public.plan_prices
  for select to authenticated using (public.is_gym_owner(organization_id));
revoke all on public.membership_types, public.plan_prices from anon, authenticated;
grant select on public.membership_types, public.plan_prices to authenticated;
revoke all on function public.validate_active_plan_price() from public, anon, authenticated;
revoke all on function public.prevent_subscription_snapshot_rewrite() from public, anon, authenticated;
revoke all on function public.sync_legacy_package_active_flag() from public, anon, authenticated;

commit;
