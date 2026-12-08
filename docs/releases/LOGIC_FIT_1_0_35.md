# Logic Fit 1.0.35 — Sessions interface refinement

Installed 25 November 2026 at the existing `dist/TOP-GYM/TOP-GYM.exe`.

## Changes

- Dashboard: prominent primary Add session action; Add member and Check-in use
  coordinated secondary buttons with the same height; refresh follows actions.
- Fixed the navigation label adapter: Arabic now shows **إدارة الحصص**, not the
  internal `sessions` route ID. English remains Sessions management.
- Session prices: responsive package cards, approved price, active/default
  badges, editor/date attribution and a separate expandable price history.
- Session history: one search/period/status toolbar; additional package, staff
  and ordering controls are grouped in a collapsible section. No duplicate
  reports heading inside the management page.
- Four compact collection summary cards, expandable detailed metrics and a
  grouped table with centered headers, trainee/code, package, date/employee,
  price, collection/method, refund, status and a final Details action.
- Quick registration: separate collection and optional trainee sections with
  responsive fields. Price, cancellation and detail dialogs use clearer spacing,
  labels and shared identity-aware surfaces. Detail modal retains every field.
- Existing repositories, authorization, transactions, branch scope, accounting,
  report queries and PDF service are reused without modifications.

## Changed source files

- `lib/app/app_root.dart`
- `lib/app/localization/top_gym_text.dart`
- `lib/features/sessions/presentation/sessions_screen.dart`
- `lib/features/sessions/presentation/session_dialogs.dart`
- `lib/features/sessions/presentation/session_components.dart` (new)
- `lib/features/sessions/presentation/session_history_body.dart` (new)
- `lib/features/reports/presentation/reports_screen.dart`
- `lib/l10n/app_ar.arb`, `app_en.arb`, generated localizations and message dispatch
- `tool/session_ui_messages.json`
- `test/sessions_widget_test.dart`, `test/reports_dashboard_widget_test.dart`
- `pubspec.yaml` (1.0.35+20261125)

## Actual verification

- Changed Dart files formatted; final `flutter analyze --no-pub`: no issues.
- **2 focused widget workflows passed**: sessions registration, default price,
  package selection, optional anonymous visitor, price editing with historical
  preservation, history/details, cancellation/refund, file-backed persistence,
  reports navigation/period filters and Dashboard period isolation.
- Widget captures reviewed at 1920/1366/1024/600 widths; AR/EN, light/dark,
  registration and history layouts. No overflow exceptions in final checks.
- Initial verification caught missing Material surfaces behind expansion tiles;
  corrected their ink/hover rendering rather than suppressing the assertions.
- Arabic and English report PDFs generated using the existing print service.
  Physical printing was not retested for this visual-only change.
- One cached Windows release build succeeded. No staging runtime or additional
  installed application was created.
- After the user closed the running app, all **25 runtime files** were copied
  and hash-verified. Existing permanent path and shortcuts were preserved.
- Permanent executable opened successfully; existing staff-login screen was
  observed. No credentials entered and no synthetic real-data operations made.
  The app was left open for the user. No long native acceptance suite was rerun.
- Read-only verified backup and post-startup comparison: **all rows of all 21
  tables identical**, schema 8, 8 members, 1 local account, **86 pending outbox
  operations unchanged**, integrity `ok`, zero foreign-key violations.
- Supabase was not contacted or enabled. No migration or business-rule change.

Evidence: `dist/.evidence/sessions-ui-1.0.35/` (automated-test screenshots,
PDFs, check/build logs, data fingerprints and installation manifest).

## Measured timings and rollback

- Final successful focused test run: 30.77 seconds (earlier failed checks:
  36.69 and 33.20 seconds, repaired before release).
- Final analyzer: 11.37 seconds wall time (7.2 seconds analyzer-reported).
  Initial cold analysis reported 112.4 seconds and ten brace lints, all fixed.
- Windows Release: 97.49 seconds including Flutter command startup.
- Verified backup, rollback, copy and hashes: 3.71 seconds; subsequent native
  startup/read-only verification performed separately.
- Audit/implementation time was not independently instrumented; no estimate
  is represented as measured time.

Runtime rollback:
`dist/.rollback/TOP-GYM-before-20261125-175211/`

Database backup:
`%TEMP%/top-gym-alpha/backups/pre-ui-1.0.35-20261125-175211.sqlite`

For rollback, close normally, restore the verified 1.0.34 runtime bundle and
verify hashes. Both versions use schema 8. Do not restore an older database or
discard any operations recorded after this release. The installed manifest is
the authoritative release record; previous evidence remains historical.
