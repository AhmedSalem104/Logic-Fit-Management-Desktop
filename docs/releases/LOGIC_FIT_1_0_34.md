# Logic Fit 1.0.34 — Single sessions

The login form now displays the approved Logic Fit brand asset instead of the
generic fitness icon, as requested during final verification.

## User workflow

1. Open **Sessions management → Session prices** for the selected branch.
2. Owner/manager approves a price per active package and selects the default.
   No real prices are seeded or guessed. The first active approval becomes the
   default if none exists. Package subscription prices are unchanged.
3. Dashboard **Add session** opens the quick dialog. Name, Egyptian mobile
   number, WhatsApp and notes are optional. The approved price is prefilled.
4. The positive-payment button explicitly acknowledges actual collection.
   Cash/Transfer remain manual bookkeeping choices. Zero payment creates no
   receipt. Partial/unpaid requires a disposition and creates no anonymous debt.
5. Sessions History and Reports → Single sessions report provide search,
   period/package/staff/status filters, branch scope, sorting, pagination,
   details, metrics and branded PDF preview/save/print.
6. Owner/manager can cancel from details after confirming the actual refund.
   All history remains; the shared refund ledger is updated once.

## Integration and safety

- Schema 8 adds session prices, price-change history and purchased sessions.
- The original payments/refunds ledger is reused. Dashboard and collection /
  refund reports include session receipts and refunds without double counting.
- Session, optional receipt, audit and outbox commit atomically. Stable UUIDs,
  request hashes and a unique session-payment relationship reject duplicate
  processing. All writes verify current local role and active branch grants.
- Snapshots preserve historical prices. Packages with session price/history
  references archive safely instead of violating foreign keys.
- Day-pass visits are reported separately. No member, subscription or member
  attendance row is invented. Existing daily attendance limits and automatic
  checkout rules are unchanged.
- Known-customer day-pass credit is **not** supported by the existing
  subscription-receivable engine. This workflow explicitly treats the unpaid
  difference as uncollected/non-receivable. It never silently creates debt.
- No Supabase project was contacted, migrated or enabled. New operation types
  remain pending; future hosted handlers require separate implementation and
  authorization before synchronization is enabled.

## Actual verification

Evidence folder: `dist/.staging/sessions-1.0.34-evidence/`.

- `dart format`: changed Dart files formatted.
- `flutter analyze --no-pub`: no issues.
- Full Flutter suite: **164 passed, 3 optional skips**. Optional legacy-copy and
  hosted/local-cloud tests were not represented as executed.
- Final focused regression after dialog/PDF refinements: **19 passed**.
- Native Windows acceptance: real Flutter Windows application, isolated
  file-backed SQLite, normal first-owner/login/branch flow, anonymous session,
  package/price selection, price editing, history, cancellation/refund,
  AR/EN, Light/Dark, 1920/1366/1024/600 widths and restart persistence.
- Native printing integration verifies Windows print capability and actual
  rasterized PDF preview pages. AR/EN PDFs are generated and visually inspected.
  Physical paper output is not claimed as tested.
- Verified copy of the real schema-7 backup upgrades to schema 8 with all
  values in all 18 original tables preserved, zero foreign-key violations,
  SQLite integrity OK and **78 pending outbox operations unchanged**.
- Financial example verified: 2000 EGP subscriptions + 300 EGP sessions -
  100 EGP actual refunds = 2200 EGP net receipts.
- Injected outbox failure rolls back both session and receipt. Same-ID retry
  succeeds once; changed request under the same ID is rejected.
- Cancellation UI regression discovered and fixed: its reason controller now
  belongs to the dialog State and is disposed after the close transition,
  preventing use-after-dispose during refund confirmation.
- An older installed executable was reopened after the forward schema existed.
  It lowered SQLite's version marker to 7 without removing the v8 tables.
  The forward migration now inspects actual tables/columns, avoiding recreation
  of sessions or replacement of existing receipt IDs. A populated file-backed
  regression covers sessions, receipts, refunds, audit and outbox preservation.
- The initial real-data backup predates 14 appended appearance/language settings
  audit events. Original rows remain byte-for-value identical. Release
  verification explicitly checks these append-only events; it does not allow
  financial, account, member, attendance or outbox differences.

Installation outcome, exact hashes, backup and rollback paths are recorded in
`dist/TOP-GYM/release-manifest.json` after installed launch verification.

## Installed outcome — 25 November 2026

- **1.0.34+20261125** installed at the existing `dist/TOP-GYM/TOP-GYM.exe`.
  All 25 staged runtime files were hash-verified after copying while no app
  process was running. Staged startup and normal close passed.
- The permanent executable was launched with a synthetic database, then with
  the existing real database. The user signed in, edited session prices and
  registered an anonymous 30 EGP cash session. Its detail dialog showed one
  30 EGP receipt, no refund and no receivable. No credentials were entered by
  the agent. The app was left open because the user had begun real work.
- Schema 8 passed integrity and foreign-key checks. All pre-install business
  rows, accounts and the original **78 pending operations** were preserved.
  The verified post-install snapshot contains **82 pending operations**:
  three user price changes and one session registration were appended.
  The only modified pre-existing settings row was the outbox sequence counter,
  which correctly advanced. No operation was acknowledged, cleared or sent.
- Final full suite: **164 passed / 3 optional skips** in 132.06 seconds.
  Final Windows acceptance: passed in 80.52 seconds including debug build.
  Final Windows Release build: passed in 78.16 seconds including tooling.
  The latest real database copy recovery test additionally passed (1 test),
  preserving all values across all 21 tables. Analysis reported no issues.
- Rollback bundle: `dist/.rollback/TOP-GYM-before-20261125-171642`.
  Pre-install backup: `%TEMP%/top-gym-alpha/backups/top_gym_alpha_pre_1.0.34_20261125-171642.sqlite`.
  Pre-schema-8 backup: `%TEMP%/top-gym-alpha/backups/pre-sessions-20261125-161629.sqlite`.
  Post-install verified backup: `%TEMP%/top-gym-alpha/backups/post-sessions-verified-20261125-172116.sqlite`.
- Screenshots: `dist/.staging/sessions-1.0.34-evidence/windows/` includes
  `login-logo.png`, `quick-session-ar.png`, `prices-1366.png`,
  `history-1366.png` and `pdf-preview.png`, plus responsive/theme variants.
  These screenshots use synthetic data.
- Physical printer output remains unverified. Session customer credit remains
  unsupported; uncollected amounts never become anonymous debt. Hosted session
  synchronization is not implemented or enabled.

## Main changed files

- `lib/data/local/tables.dart`, `app_database.dart`, `app_database.g.dart`,
  `database_backup_service.dart`
- `lib/features/sessions/data/sessions_repository.dart`
- `lib/features/sessions/presentation/session_dialogs.dart`, `sessions_screen.dart`
- `lib/data/repositories/gym_repository.dart`, `gym_reports.dart`
- `lib/features/reports/domain/gym_report.dart`,
  `lib/features/reports/presentation/reports_screen.dart`
- `lib/app/app_root.dart`, `providers.dart`,
  `navigation/app_route_registry.dart`, `widgets/workspace_sidebar.dart`,
  `services/logic_fit_print_service.dart`
- `lib/l10n/app_ar.arb`, `app_en.arb`, `message_index.json`, generated messages;
  `tool/generate_message_dispatch.py`, `tool/session_messages.json`
- Sessions domain/widget/copy-migration tests and Windows integration test;
  existing schema assertions/report fixtures and navigation golden baselines
- `scripts/verify_sessions_migration.py`, `pubspec.yaml`
- `docs/architecture/SINGLE_SESSIONS.md`, this report

## Rollback

The previous stable bundle and a verified pre-install database backup are
retained. Never copy test data into the real database. Before schema migration,
binary rollback is sufficient. After real schema-8 transactions, prefer a
forward repair; restoring a schema-7 backup would discard newer sessions and
must never be automatic. Preserve both databases if recovery is required.

The permanent application path remains `dist/TOP-GYM/TOP-GYM.exe`.
Staging/evidence/rollback directories are internal; no additional user-facing
release directory or shortcut is created.
