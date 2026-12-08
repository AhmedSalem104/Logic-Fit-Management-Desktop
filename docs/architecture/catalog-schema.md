# Catalog schema and history contract

## Source and seed data

The approved pricing source is `C:\Users\B-SMART\Downloads\الاشتراكات والباقات - Top Gym.pdf`, one page. It is the source for the initial seed matrix only. It is not runtime pricing logic: adding or editing a package, type, or price changes the local database, and subscriptions read the current active price from SQLite.

| Membership type | Duration | Gym Only | Gym + Cardio |
|---|---:|---:|---:|
| `monthly` | 1 calendar month | 350 EGP | 400 EGP |
| `half_month` | 15 days | 180 EGP | 200 EGP |
| `quarterly` | 3 calendar months | 1,050 EGP | 1,200 EGP |
| `semiannual` | 6 calendar months | 2,100 EGP | 2,400 EGP |
| `annual` | 12 calendar months | 4,200 EGP | 4,800 EGP |
| `two_month` | 60 days | 700 EGP | 800 EGP |

Values are stored as integer piasters. Prices are independent per pair; the monthly price is never multiplied to derive another term.

## Entity relationships

```mermaid
erDiagram
  MEMBERSHIP_PLANS ||--o{ PLAN_PRICES : offers
  MEMBERSHIP_TYPES ||--o{ PLAN_PRICES : prices
  MEMBERS ||--o{ SUBSCRIPTIONS : purchases
  MEMBERSHIP_PLANS ||--o{ SUBSCRIPTIONS : referenced_by
  MEMBERSHIP_TYPES ||--o{ SUBSCRIPTIONS : referenced_by
  PLAN_PRICES ||--o{ SUBSCRIPTIONS : snapshot_source
  SUBSCRIPTIONS ||--o{ PAYMENTS : collects
  SUBSCRIPTIONS ||--o{ REFUNDS : refunds
```

`MembershipPlans`, `MembershipTypes`, and `PlanPrices` are defined in `lib/data/local/tables.dart`. Schema v4 adds these catalog tables and adds nullable historical foreign keys plus snapshot columns to existing subscriptions. Existing v3 records remain; migration never resets member, subscription, payment, refund, attendance, audit, outbox, or account tables.

| SQLite table | Identity and constraints | Lifecycle |
|---|---|---|
| `membership_plans` | UUID primary key; unique code; Arabic name; optional description; active flag; created/updated/archive timestamps; legacy `duration_months` and `default_price_minor` columns retained for backward compatibility | Unused package can be physically deleted after its price rows are individually audited. Referenced package is deactivated and archived. |
| `membership_types` | UUID primary key; unique code; Arabic name; `duration_unit` is `days` or `months`; `duration_value > 0`; active flag; timestamps | Unused type can be deleted after its prices are individually audited. Referenced type is deactivated and archived. |
| `plan_prices` | UUID primary key; package/type FKs; integer price `>= 0`; active flag; timestamps; partial unique index permits only one active, unarchived row for each package/type | Unreferenced price can be updated or deleted. Referenced price edits archive the prior row and create a new current row. Referenced deletion archives. |
| `subscriptions` | Existing member and package FKs plus nullable catalog FKs; immutable plan/type name/code, duration unit/value, start/end, original price, discount and final-price snapshots | Mutable catalog fields do not rewrite purchased terms. Foreign catalog rows stay archived while historical subscriptions reference them. |

SQLite `beforeOpen` creates duration validation triggers and the partial unique active-price index. Repository validation repeats those checks before inserts/reactivations and supplies user-facing errors. Existing `plan_prices` rows use a nonnegative `CHECK`; foreign keys are enabled and migration validation runs `PRAGMA foreign_key_check`.

Every catalog mutation requires an enabled local Owner or Manager, and the repository writes the catalog row, per-operation audit event, and versioned ordered sync-outbox event inside the same transaction. Deleting an unused package or type emits audit/outbox deletion events for every dependent price before deleting those price rows. Any failure rolls the transaction back.

## Migration and local data evidence

The live local Alpha database was found at schema v3 with non-empty member, subscription, payment, attendance, audit and outbox records. It was not opened for migration or acceptance testing. A SQLite online backup was created and verified with `integrity_check`, row counts and payment/refund totals. The immutable pre-v4 backup is stored at `C:\Users\B-SMART\Desktop\Managment system desktop\_local_data_backups\top_gym_alpha_pre_v4_20261121.sqlite`.

An isolated copy was migrated with Drift v3→v4 and startup seeding. Automated verification confirmed all historical member/subscription/payment/refund/attendance/audit/outbox counts and payment/refund totals unchanged, historical plan/date/price/discount snapshots unchanged, `user_version=4`, `integrity_check=ok`, and no foreign-key violations. See `test/alpha_copy_migration_test.dart` and `test/catalog_migration_test.dart`.

## Cloud mapping

The PostgreSQL counterpart must preserve UUID identity, independent plan/type price rows, soft archival, unique-active-pair behavior, snapshot semantics, and server-side validation. Hosted Supabase Production has not been changed. Until a development Supabase project and authenticated environment are confirmed, SQLite remains the only verified writer.
