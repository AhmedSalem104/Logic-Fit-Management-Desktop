# Store visual refinement — 1.0.37+20261126

## Scope and preserved behavior

The nine Store destinations now follow the existing Logic Fit workspace layout:
page title and prominent primary action, compact search/period/status toolbar,
labelled contextual filters, and separate content surfaces. Existing repository
calls, permissions, posting operations, stock and money calculations are retained.
No SQLite migration, Supabase configuration or outbox processing was added.

| Area | Changes |
|---|---|
| Store overview | Responsive metrics use the available width; consistent section headers and chart panels; today and period data remain separate. |
| Products | Clear product identity/status, price and SKU panel, warehouse/retail balances, barcode and consistent tooltip actions. |
| Customers / suppliers | Identity/contact information separated from account balances and actions. |
| Sales / purchases | Labelled filters, centered table headings/cells, readable financial values, status badges, full-width tables and pagination. |
| Inventory | Labelled location/stock filters, dynamically sized action column, preserved transfer/count entry points. |
| Returns | Shared report/table treatment, clearer source items, settlement amounts and confirmation form. |
| Reports | All nine report selectors wrap visibly; labelled report filters; report identity/branch and print action grouped; consistent metric grid and detail table. |
| Dialogs | Shared tinted header/footer, clear close/cancel/save actions, always-visible field labels, section headings, readonly surfaces and responsive grids. |
| POS / purchase entry | Separate invoice information, items, payment/settlement and summary sections; barcode/cart and payment confirmations preserved. |
| Invoice details | Labelled immutable metadata, totals, item/payment/return tables, audit, attachments and existing PDF actions. |

Shared widgets added in `store_components.dart`: section headings, values,
semantic badges, accessible action buttons, metric grid, labelled filter rows
and empty states. Colors come from the existing dynamic theme and semantic tokens.
Arabic/English UI copy uses the existing ARB/generated localization mechanism.

## Actual verification

- Changed Dart files formatted.
- `flutter analyze --no-pub`: no issues (9.3 seconds analyzer-reported).
- Store unit, persistence and widget suite: **25 passed, 1 optional skipped**;
  command elapsed **28.015 seconds**. The optional v8 migration-copy test requires
  its backup environment variable; this presentation-only update keeps schema 9.
- SQLite-backed widget acceptance captures all nine screens at 1920, 1366,
  1024 and 600 logical pixels; AR/EN and Light/Dark included. No overflow remains
  in those scenarios.
- All nine report tabs are exercised. Ten editor types are opened and closed
  at desktop/compact widths, including product/SKU/category/customer/supplier,
  purchase, transfer, count, settlement and reversal.
- Functional acceptance posts a barcode sale exactly once, opens invoice
  details, performs an actual refund/stock return, validates product entry,
  generates AR/EN PDF and navigates the existing login/branch/Store shell using
  an isolated fixture. No real account or financial record is used.
- A narrow action-column overflow found during review was corrected by sizing
  the column from its actual actions. The final acceptance passes.
- Nine database/domain/security-related source files recorded in the previous
  release checkpoint are byte-identical (`source-scope.json`).

Evidence: `dist/.evidence/store-ui-20261126/`. Screenshots under `widgets/` are
Flutter widget-renderer captures, not a claim of manual hardware testing.
Before captures remain under `dist/.evidence/store-v9/widgets/`.

## Files changed

- `lib/features/store/presentation/store_components.dart`
- `lib/features/store/presentation/store_screen.dart`
- `lib/features/store/presentation/store_dialogs.dart`
- `lib/l10n/app_ar.arb`, `app_en.arb`, generated localization and message adapter
- `tool/store_messages.json`
- `test/store_widget_test.dart`
- `pubspec.yaml`
- Task edit/install helpers and this evidence report

## Release and data integrity

Permanent path: `dist/TOP-GYM/TOP-GYM.exe`. Installation requires successful
analysis/tests/build, application closure, verified backup/rollback and matching
runtime hashes. Final installed status and exact data/rollback paths are recorded
in `dist/TOP-GYM/release-manifest.json` and this task's `install-manifest.json`.

**Installed and verified:** 2026-11-26 00:23 Cairo, version **1.0.37+20261126**.
Windows Release completed successfully in **69.877 seconds** (Flutter reports
68.3 seconds). Backup, rollback, copy and hash verification took **2.109 seconds**.
All 25 runtime files match the build output; the exact permanent executable was
observed responsive at login. No live authentication or transaction was submitted.

Read-only post-install comparison: **all 37 tables and every stored cell match**
the immediate pre-install snapshot. Schema remains **9**, integrity is OK,
foreign-key violations are zero, and all **91 pending outbox records**, including
their IDs, payloads and states, are unchanged. Eight members and the existing
staff account/settings remain preserved. This count reflects the actual database
at this installation, rather than the prior release's older baseline.

- Runtime rollback: `dist/.rollback/TOP-GYM-before-20261126-002228/`
- Consistent SQLite backup:
  `%TEMP%/top-gym-alpha/backups/pre-store-ui-1.0.37-20261126-002228.sqlite`
- Comparison: `dist/.evidence/store-ui-20261126/post-install-database.json`
- Permanent Release capture:
  `dist/.evidence/store-ui-20261126/installed-release-login.png`

Rollback is runtime-only for this schema-compatible visual update. Never replace
the current database with the backup if subsequent user operations exist.

Physical scanner/printer acceptance is unchanged by this visual update. PDF
generation and keyboard barcode input were exercised; hardware results are not
claimed. Cloud synchronization remains disabled.
