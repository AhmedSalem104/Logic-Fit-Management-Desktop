# Branches & Sections — Phase B

**Date:** 2026-11-24  
**Scope:** Local branch foundation, section classifications, existing-account grants, v6→v7 migration, and isolated validation.  
**Cloud:** No Supabase connection, migration, or data upload was performed.

## Approved defaults

- Seed branch: `TOP GYM — الفرع الرئيسي`, code `MAIN`, stable UUID `7f341854-36a8-5fca-88e4-33be0d25c701`.
- Optional section classifications: `men`, `women`, and `mixed`; all are available for future classification. Existing members stay unclassified (`section_id = NULL`).
- Owner authorization covers every non-archived branch. Manager and Staff require explicit branch assignments; existing accounts are granted only `MAIN`.
- Normalized phone uniqueness remains global. No phone index or validation scope was changed.
- Existing catalog data remains shared across branches. Branch transfers, a picker/switcher, branch administration UI, and section selection UI are not part of this base-model phase.

## Implemented

- Drift schema version 7 registers `branches`, `branch_sections`, and `user_branch_assignments`, plus nullable branch references for members, subscriptions, payments, refunds, financial adjustments, freezes, attendance, audit rows, and outbox rows.
- The forward-only v6→v7 migration inserts the deterministic `MAIN` branch and the three section codes, assigns existing operational/history rows to `MAIN`, and leaves member sections null. It records one system migration audit entry. It does not change existing outbox payloads or create outbox operations.
- Startup bootstrap is idempotent and validates the reserved `MAIN` identity. Newly created local staff accounts receive a `MAIN` grant in the same account transaction.
- `BranchAuthorizationService` rejects disabled accounts and unknown/archived branches, denies unassigned Manager/Staff, grants Owner access to every non-archived branch, and rejects writes to inactive branches.
- `BranchRepository` exposes accessible branch listing and owner-only audited employee assignment.
- Gym repository operations currently authorize against the `MAIN` context. Global uniqueness and existing attendance/finance rules are unchanged.

## Verified source database and backup

The live application database was inspected read-only at `%TEMP%\top-gym-alpha\top_gym_alpha.sqlite`. It is schema v6, has one configured club profile, no pre-existing branch/section/organization identifiers, one local staff account, and no second branch dimension in the stored schema. This supports the approved single-club legacy backfill to the designated main branch. No member names, phone numbers, credential material, audit JSON, or outbox payload JSON were read into the report.

The previous Phase A backup was stale: it had 4 attendance rows, 109 audits, and 62 pending outbox operations. The current database had changed. A fresh SQLite Online Backup was therefore created and verified against the live DB without copying WAL files or changing the source:

`C:\Users\B-SMART\Desktop\Managment system desktop\_local_data_backups\top_gym_alpha_pre_branch_v7_20261124_02.sqlite`

SHA-256: `8a7d88c67b4f0508bf39d966a5387e27e5da1ce5b2eddad0aae350c6004bc5e2`

At backup time both source and backup reported `integrity_check = ok`, zero foreign-key violations, schema v6, and matching table counts and financial totals:

| Data | Rows / amount |
|---|---:|
| Members / subscriptions | 8 / 8 |
| Plans / types / prices | 2 / 6 / 12 |
| Payments / refunds / adjustments | 5 / 1 / 0 |
| Payments / refunds / adjustments totals | 235,000 / 20,000 / 0 minor units |
| Attendance / audit / local staff | 5 / 112 / 1 |
| Outbox | 64 pending of 64 total |

The pre-migration verification found 64 pending outbox operations (the older 62-operation count was from a stale backup). Immediately before the live migration, the new backup and source had identical logical database digests; the final pre/post migration outbox payload digest was `d0033cff9a3faca6ebd61249d80e092f04f2ce2e2c1abc1f81682e4df6c265d0`. All 64 remained pending; none was deleted, replayed, uploaded, or edited.

## Isolated migration evidence

The fresh backup was copied to `%TEMP%\top_gym_branch_test\phase_b_migration_source_v6.sqlite`; the test opened only this disposable copy. `test/branch_v7_copy_migration_test.dart` migrated it from v6 to v7 and verified:

- SQLite integrity `ok`, zero foreign-key violations.
- `MAIN` exists exactly once; `men`, `women`, and `mixed` are present.
- Each legacy branch-scoped row has `MAIN`; all 8 existing members remain without a section.
- Existing staff branch-assignment count matches the local account count.
- Member, subscription, payment, refund, adjustment, freeze, attendance, catalog, settings, and outbox row counts are preserved; the only expected count increase is one migration audit row.
- Integer-minor-unit payment/refund/adjustment totals are unchanged.
- All 64 outbox states, sequence metadata, payload hashes, and per-operation payload-content digests are equivalent before and after migration; pending count remains 64. The test hashes payload content in-process and never logs the private payload JSON.

Branch authorization and global phone-uniqueness tests cover owner access to another branch, Manager/Staff denial without a grant, explicit grants, disabled account/branch denial, null member classification, bootstrap idempotency, and duplicate phone rejection across branches.

## Live migration and installed build verification

The final online backup was created immediately before migration:

`C:\Users\B-SMART\Desktop\Managment system desktop\_local_data_backups\top_gym_alpha_pre_branch_v7_final.sqlite`

SHA-256: `8a7d88c67b4f0508bf39d966a5387e27e5da1ce5b2eddad0aae350c6004bc5e2`. Before migration it matched the live v6 database with logical dump digest `fb2ce63a2afd7168bce1cf2d627fc3a860415e9a46c2db33455685f86f697f1a`, `integrity_check = ok`, zero foreign-key violations, and the row counts and financial totals listed above.

The staged Windows build opened the existing database, applied the forward-only Drift v6?v7 migration, and showed the existing-account login screen. Afterward:

- Schema version is 7; `integrity_check = ok`; `foreign_key_check` returns zero rows.
- Counts remain: 8 members, 8 subscriptions, 5 payments, 1 refund, 0 adjustments, 0 freezes, 5 attendance visits, 113 audit rows, and 64 outbox rows. The single audit-row increase is the migration record.
- Financial totals are unchanged: payments 235,000; refunds 20,000; adjustments 0 minor units.
- Exactly one active `MAIN` branch exists with the approved Arabic name. Section codes `men`, `women`, `mixed` are enabled, and all 8 historical members remain without a section.
- Every historical branch-scoped row is assigned to `MAIN`; no scoped row remains unassigned. The existing Owner has a `MAIN` assignment; owner-wide access to future non-archived branches is enforced by `BranchAuthorizationService`.
- All 64 outbox operations remain pending with the same payload digest and metadata. No Supabase connection or upload occurred.

The verified build was installed in the existing permanent directory `dist/TOP-GYM/`; the stable executable and bundle hashes match staging. A rollback bundle was preserved at:

`C:\Users\B-SMART\Desktop\Managment system desktop\top_gym_app\dist\.rollback\TOP-GYM-before-branches-v7-20261124-212223`

The installed executable opened from its stable path using a fresh isolated database; it showed the first-owner provisioning screen, and the window closed normally. That isolated database is schema v7 with one MAIN branch and zero member rows. The real member database was not used for this launch smoke after migration.

## Remaining work

Phase B established the safe local schema, authorization foundation, and legacy MAIN backfill. The local branch context lifecycle is implemented and documented in [BRANCHES_PHASE_C_IMPLEMENTATION.md](BRANCHES_PHASE_C_IMPLEMENTATION.md): branch selection/switching, branch CRUD and staff grants, branch-scoped member and report reads, optional section assignment/filtering, and active-context enforcement across dashboard/report queries. Cloud branch synchronization remains unimplemented; hosted Supabase Production remains untouched.
