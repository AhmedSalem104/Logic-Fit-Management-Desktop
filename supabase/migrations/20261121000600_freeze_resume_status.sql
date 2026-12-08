begin;

alter table public.membership_freezes
  drop constraint if exists membership_freezes_status_check;
alter table public.membership_freezes
  add constraint membership_freezes_status_check
  check (status in ('active', 'cancelled', 'resumed'));

commit;
