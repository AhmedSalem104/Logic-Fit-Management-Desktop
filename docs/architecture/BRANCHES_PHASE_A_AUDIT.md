# Logic Fit Branches — Phase A Audit

**Audit date:** 2026-11-24  
**Scope:** Existing Flutter/SQLite/auth/navigation/repository/outbox baseline for the approved Branches & Sections specification.  
**Mode:** Read-only audit. No source behavior, database, backups, outbox rows, hosted Supabase environment, or installed executable was changed.

## Result

Phase A found no existing multi-branch implementation in the Flutter application or local SQLite schema. The active database is schema version 6 and currently represents the single-club installation. Branch/section support therefore needs an additive, forward-only migration and cross-cutting repository authorization; it cannot be implemented securely as a screen-only filter.

The migration is **not ready to write**. The approved specification explicitly requires identifying the real legacy branch and confirming its historical ownership before backfilling existing records. Neither the current schema nor the audited code identifies a physical branch. Do not infer one from the club-level settings.

## Evidence reviewed

- `lib/data/local/app_database.dart`: Drift table registry and migration strategy; `schemaVersion` is 6 with migrations through the QR-token backfill.
- `lib/data/local/tables.dart`: members, subscription snapshots, payments/refunds/adjustments, freezes, attendance, audit, settings, outbox and staff-account definitions.
- `lib/security/local_auth_service.dart`: local authentication and existing `owner`, `manager`, `staff` roles.
- `lib/app/app_root.dart`: first-owner/login flow and authenticated shell; successful login enters the shell without a branch-selection stage.
- `lib/app/navigation/app_route_registry.dart`: route access uses the existing role ordering; there are no branch guards.
- `lib/data/repositories/gym_repository.dart`: current business writes are transactional, but repository operations do not accept or authorize a branch context.
- `lib/app/providers.dart`: current providers expose one local database and one gym repository; there is no active-branch controller or branch-scoped cache key.
- `supabase/migrations`: no branch/section schema migration was found. No hosted project was contacted.

Searches found no `Branch`, `BranchRepository`, branch assignment, active branch context, branch switcher, section field, store/warehouse, or POS feature implementation.

## Verified local database snapshot

The configured database was opened read-only at `%TEMP%\top-gym-alpha\top_gym_alpha.sqlite`. No member names, phone numbers, staff usernames, passwords, audit payloads, or outbox payload JSON were read or copied into this report.

| Entity | Rows |
|---|---:|
| Members | 8 |
| Membership plans / types / prices | 2 / 6 / 12 |
| Subscriptions | 8 |
| Payments / refunds / financial adjustments | 5 / 1 / 0 |
| Freezes / attendance visits | 0 / 4 |
| Audit records | 109 |
| Local staff accounts | 1 (role count: owner 1) |
| Sync outbox | 62; all 62 are pending |

SQLite `integrity_check` returned `ok`; `foreign_key_check` returned zero violations. The database has no branch or section tables, and none of the member, subscription, payment, refund, adjustment, attendance, audit, staff, or settings tables has a branch/section column. Outbox rows have stable operation IDs, ordered sequence numbers and payload versions; their payloads were not inspected or changed.

## Current behavior that must be preserved

- Login remains username/password against local accounts. The first account is an owner. The application currently has no branch picker or branch access assignment.
- Current role checks are coarse (`owner`, `manager`, `staff`) and route visibility is role-based. Branch grants must be an additional authorization dimension; they must not grant wider role permissions.
- Member phone uniqueness is currently global across all stored member rows, including archived rows: `_assertUniqueMemberPhone` normalizes every phone before comparing it. No branch-scoped uniqueness constraint exists; preserve this behavior unless separately approved.
- Attendance has a database uniqueness rule on `(member_id, business_date)`, manual and automatic checkout fields, staff attribution, and explicit override-reason references. Branch scoping must preserve one visit per member per calendar day and the existing 60-minute closure policy.
- Subscription rows contain immutable plan, duration, price and discount snapshots. Financial history remains linked to those rows and must not be reassigned by ordinary profile edits.
- Existing outbox operations are pending and ordered. Phase B must preserve all 62 operations exactly; do not rewrite/replay them, clear them, or enable sync as part of branch setup.
- The current package/type catalog is local and global. The branch specification says pricing may remain shared initially; retain that behavior unless an existing rule is found to scope it.
- No Store/POS/warehouse module exists in this app yet. Its branch-specific warehouses belong to a future Store phase, not an improvised implementation in the gym screens.

## Schema and authorization gap map

| Area | Current state | Required design before migration |
|---|---|---|
| Branches | None | Stable branch UUID, unique code, name, contact/location, status and timestamps; no hard delete after references exist. |
| Sections | None | `men` / `women` / `mixed` classification rows owned by a branch; enabling/disabling must preserve historical member classification. |
| Staff access | One local role per account; no assignments | Explicit `user_branch_assignments`, delegated-scope checks and optional device-local last-used preference. No automatic grant to all branches. |
| Active context | None | Authenticated observable context revalidated by a domain authorization service at every sensitive read/write. A saved preference is never authority. |
| Members | No branch or section | Add primary/home branch and classification only after legacy ownership is confirmed; member transfer remains a separate excluded workflow. |
| Operational records | Subscription, finance, attendance and audit rows have no branch ownership | Define immutable transaction branch ownership and authorized SQL scoping for each operation. Keep catalogs shared initially. |
| Login / switch | Login enters shell directly; no branch switcher | Zero authorized branches denies entry; one selects automatically; multiple require an authorized picker; switching keeps the session and handles unsaved work. |
| Outbox | 62 pending, ordered, no branch columns | Version a compatible event contract only after supported operations and server validation are specified. Preserve existing events and sequence. |
| Supabase | No branch migration found; Production is protected | Prepare local/dev design later; no production access, migration or synchronization in this phase. |

## Safe migration plan

1. Confirm the real physical branch represented by the existing local history and whether **all** current members, subscriptions, payments, refunds, attendance and audit history belong to it. Record the approved branch name and unique code.
2. Confirm which of Men/Women/Mixed are enabled for that branch. Do not classify existing members by guess; retain them as unclassified until an authorized review if their section is unknown.
3. Preserve the current global normalized-phone uniqueness behavior. Keep existing roles and add explicit branch grants as a separate authorization check.
4. Create and verify a full SQLite backup, record exact counts, financial totals, foreign keys and outbox operation IDs/state/sequence, then migrate only a disposable copy first.
5. Implement one additive Drift migration (next schema version) for branch/section/assignment/context structures. Backfill historical data only with the confirmed legacy branch ID. Use a transaction, idempotent logic, foreign keys and post-migration count/totals checks.
6. Add `BranchRepository`, `BranchAuthorizationService` and an active-branch controller. Require branch context at repository entry points and constrain SQL before adding UI filters.
7. Add authorized branch management, login selection and header switching; test owner/manager/staff grant boundaries, branch cache invalidation, unsaved-work handling and cross-branch denial.
8. Extend member, attendance, subscription, finance, dashboard and report queries only after the domain invariants and legacy backfill pass on a copy. Preserve one-visit-per-day, 60-minute checkout, financial snapshots and every existing outbox row.
9. Keep Store/warehouse/POS and cloud synchronization separate follow-on phases. Do not represent branch selection as multi-device synchronization.

## Decisions needed before Phase B can backfill data

1. What physical branch (display name and unique internal code) is represented by the existing database? Confirm that all records in the audited database belong to that branch. If not, identify which records belong elsewhere; the audit deliberately did not inspect personal records to infer this.
2. Which section classifications should be enabled for this branch: Men, Women, Mixed? Should existing members remain unclassified until an authorized review?
3. Confirm initial branch access for the current owner account. The secure default is **no branch grant until explicitly assigned**; do not assume all employees can access all future branches.

Phone uniqueness scope is already global in current behavior and can remain global for the first branch release. Employee role customization, member transfer, all-branches write access, shared Store catalogs and remote cross-device operation remain out of scope/unapproved as the implementation specification states.

## Phase A acceptance

- Current database and code were audited read-only.
- The absence of branch schema, assignment, active context, picker and repository authorization is confirmed.
- The current database passed integrity and foreign-key checks with zero violations.
- The 62 pending outbox operations were counted without reading or changing payloads.
- No migration was written or applied, no production Supabase access occurred, and no executable was replaced.

**Status:** Phase A audit complete. Phase B is blocked only on the three explicit business confirmations above; continue source design work only where it does not guess legacy ownership or broaden access.
