# Logic Fit 1.0.30+20261125 — Dashboard and Reports

## Included changes

- Dashboard: six independent today/current-state cards; compact period controls;
  collections, subscriptions/renewals and attendance across the first chart row;
  payment-method split, package sales and duration sales across the second.
- Follow-up: receipt table alongside receivables, expiring memberships and recent
  renewals. Existing member actions and all alert records are retained.
- Dynamic identity colors replace fixed brand values in dashboard charts and the
  occupancy card. Long date ranges use labeled aggregate buckets. Negative net
  collection values plot below zero; chronological axis labels no longer reverse
  with RTL.
- Independent Reports route with ten tabs, authorized SQLite queries, search,
  date/type/status filters, SQL pagination, refresh and complete-filter PDF export.
- Header language switch uses saved device settings without accidentally saving
  a Settings screen's unsaved branding draft. Actual branch and sync state remain.
- Includes previously staged member correction and attendance improvements,
  including the approved 500ms attendance search and correct Cairo entry/exit time.

## Source files

`lib/app/app_root.dart`, `lib/app/dashboard_analytics_panel.dart`,
`lib/app/services/logic_fit_print_service.dart`,
`lib/data/repositories/gym_repository.dart`,
`lib/data/repositories/gym_reports.dart`,
`lib/features/reports/domain/gym_report.dart`,
`lib/features/reports/presentation/reports_screen.dart`, `pubspec.yaml`.

Tests: `test/reports_test.dart`, `test/reports_dashboard_widget_test.dart`,
`integration_test/reports_dashboard_acceptance_test.dart`, refreshed intentional
shell/header/attendance screenshot baselines. Existing business tests retained.

Report definitions and formulas: `docs/architecture/REPORTS_INVENTORY.md`.
Original reference screenshot and approved source assets remain unmodified.

## Validation evidence

Evidence root: `dist/.staging/reports-1.0.30-evidence/`.

- Formatter passed; final analyzer has no issues.
- Full suite: 139 passed, three optional skips, one visual baseline mismatch.
  That intentional dashboard screenshot change was reviewed and updated, then
  the normal shell/report suite passed all six tests. All 140 unique tests have
  passing results across these runs; the full suite was not needlessly repeated.
- The three optional skips require external cloud/migration-copy fixtures;
  they are not counted as passing tests.
- Reports tests cover all ten SQL queries, Cash/Transfer and reversals, refunds,
  signed adjustments, current balances, Cairo 12:17/12:40 attendance times,
  literal/Arabic-digit search, day boundaries, pagination and all-row export,
  owner/staff permissions, branch isolation, disabled users and unchanged outbox.
- A 32-member synthetic PDF renders over two pages with repeated table headers,
  embedded Cairo, branding and page numbers. Both pages were visually inspected.
- Windows native acceptance covers authenticated login/branch entry, dashboard
  period independence, ten report tabs, search, responsive sizes and PDF rendering.
  The initial test waited for global frame quiescence while a loading indicator
  remained behind the PDF modal. Its replacement waits for native print
  capabilities, actual rasterized pages and image decoding, with bounded waits.

Screenshots: `widgets/` and `windows/` under the evidence root; sizes 1920, 1366,
1024 and 600, light mode; dark mode at 1366; follow-up and print preview captures.
Screenshots contain isolated synthetic data only.

## Safety and rollback

No schema migration (Drift v7 preserved). No cloud access or sync activation.
The installer first verifies a read-only SQLite backup and all-table fingerprints,
then preserves the old complete runtime in `dist/.rollback/`. It copies only
runtime files to `dist/TOP-GYM`, verifies hashes and rechecks database equivalence.
Installation state, exact backup and rollback paths are in the evidence directory's
`install-state.json` after successful installation. The permanent release manifest
records the installed version and isolated stable-path launch verification.

If installation or launch verification fails, restore the previous bundle using
`stage-install.ps1 -Mode Rollback`, with the app closed. Never replace SQLite with
an application bundle or an isolated test database.

## Limits

- Physical paper output is not verified on a connected printer. PDF generation,
  native Windows preview and the available printing capability are tested.
- PDF exports above 20,000 matching records require narrowing the filters; the
  application shows an explicit message instead of silently truncating records.
- Existing hosted cloud synchronization blockers remain; sync stays disabled.
- A reports query is refreshed on tab entry/filter change/manual refresh; it is
  not a live subscription to every database row.

## Installation verified — 2026-11-25

Installed **1.0.30+20261125** to `dist/TOP-GYM/TOP-GYM.exe`. All 25 runtime
hashes match the validated stage. Both stage and installed executable opened
with separate empty SQLite databases and closed normally; no process remains.
The installed file's Windows product version was checked directly.

Post-launch comparison with the pre-install consistent backup confirms all 18
real database table fingerprints unchanged: eight members, one local staff
account, **69 pending outbox operations**, schema v7, integrity `ok`, zero foreign
key violations. No real account or member data was used by the UI tests.

- Rollback bundle: `dist/.rollback/TOP-GYM-before-20261125-135531` (previous 1.0.27).
- Database backup: `%TEMP%/top-gym-alpha/backups/top_gym_alpha_pre_1.0.30_20261125-135531.sqlite`.
- Windows Release build: 87.344 seconds wall time.
- Final native Windows acceptance including Debug compilation: 79.703 seconds,
  one passing integration test with actual PDF raster/image verification.
- Final `flutter analyze --no-pub`: no issues (5.3 seconds analyzer time).
- Stage/installation/audit timings were not individually measured; no estimates
  are presented as measurements. Detailed command timings are in the evidence.

The permanent `release-manifest.json`, `STAGE_VERIFICATION.json` and
`RELEASE_INFO.txt` now describe this installed version and its evidence.
