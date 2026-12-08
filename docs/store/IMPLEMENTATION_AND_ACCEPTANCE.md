# Logic Fit Store — implementation and acceptance

Subsequent installed presentation refinement: **1.0.37+20261126**. See
[the UI review, screenshots and installation evidence](UI_REFINEMENT_2026-11-26.md).
The results below remain the historical Store v9 implementation acceptance.

Date: 2026-11-25. Source specification revision 1.0 is unchanged.
Open decisions are resolved by the user's explicit delegation; see
[decisions, formulas and operating instructions](STORE_DECISIONS_AND_FLOWS.md).

## Coverage

The nine existing-shell navigation destinations use actual authorized,
branch-scoped SQLite repositories. Detail/edit/POS workflows are centered modals.
No separate Store login, sample production catalog, cloud connection or live
database reset was introduced.

| Spec | Implemented entry point | Verification |
|---|---|---|
| ST-01 Store overview | Today/period metrics, four aggregate charts, dues/low-stock/returns follow-up | Repository period/DST/accounting tests; responsive screens and shell navigation |
| ST-02 Product index | Search/name/SKU/barcode, status/category/type filters, image/price/two-location balances | SQLite/UI search, responsive product cards |
| ST-03 Product/SKU editing | Simple/variant products, attributes, approved prices, units, generated barcode, archive | Six-variant/uniqueness/snapshot tests; real UI create/validation/save |
| ST-04 Product details | SKUs, reference cost for permitted roles, price history, movements and source documents | Repository snapshot/cost authorization; detail actions |
| ST-05 Categories | Create/edit/archive from Products | Transactional catalog implementation; unit validation/uniqueness |
| ST-06 POS | Scanner keyboard + Enter, cart, two-level discounts, named/walk-in payment rules | Native UI barcode sale; exact-discount, credit, stock/idempotency tests |
| ST-07 Sales index | Search, date/status/customer filters, payment methods, paid/outstanding | Real posted invoice refresh; financial tests |
| ST-08 Sales details | Lines, totals, payments/reversals, due date, returns, audit, attachments and PDF | UI invoice/return; payment/reversal/audit tests |
| ST-09 Purchase index | Search, date/status/supplier filters and actual amounts | Repository purchasing tests; responsive UI |
| ST-10 Purchase posting | Supplier, entered costs, independent shipping, payments/due, MAIN receipt | Atomic stock/finance tests and rollback |
| ST-11 Purchase details | Historical lines, shipping/payments/due, attachments, returns/PDF | Snapshot, supplier-return and attachment tests |
| ST-12 Suppliers | Search/status, details, purchase/payment/outstanding totals, edit/archive | Party/report aggregation and authorization |
| ST-13 Supplier account | Invoice list, valid chronological movements, outstanding/credit, PDF | Statement/report reconciliation |
| ST-14 Inventory | MAIN/RETAIL, saleable/quarantine, low/empty filters, ledger balances | Stock conservation/negative-stock/ledger tests |
| ST-15 Transfers | Atomic direct transfer and history from Inventory; source document from product movements | Atomic transfer, branch isolation, stock tests |
| ST-16 Counts | Owner-approved quantity/reason with revision conflict detection; history/report | Count revision/permission/immutability tests |
| ST-17 Customers | Named parties, contact, balances, due invoices, credit/account statement | Anonymous debt rejection and credit replay tests |
| ST-18 Settlements | Manual multiple-method collections/payments, references, append-only reversal | Financial invariants, duplicate prevention and rollback tests |
| ST-19 Customer returns | Original remaining quantities, exact discounts, refund/debt/credit, quarantine | Native UI refund/stock return; partial/split/concurrent tests |
| ST-20 Supplier returns | Original quantities, chosen stock location, refund/payable/credit, shipping kept separate | Supplier-return financial/stock tests |
| ST-21 Reports | Sales, collections, inventory, purchases, receivables, payables, returns, counts, product/profit performance; relevant date/search/party/product/category/location/method filters | Aggregation/filter tests; AR/EN PDF generation and visual inspection |

This is functional implementation coverage, not a claim that every permission,
button, hardware device and operating-system print dialog has been manually
tested. Native acceptance exercises the critical UI path below; other listed
flows have repository/widget coverage.

## Verified critical paths

- Atomic purchase → MAIN stock → direct transfer → RETAIL → sale → collection.
- Full/partial/deferred payment, named-party credit, replaying the same operation,
  changed-payload rejection and rollback when outbox insertion fails.
- Exact fixed/percentage discounts and partial-return allocations, including
  large intermediate calculations.
- Partial return allocations to actual refund/debt/credit; no excess refund or
  duplicate quantity, quarantined damaged goods, supplier shipping separation.
- Payment reversal preserves original record, restores debt and due date,
  excludes the incorrect collection from shared reports, supports safe retry;
  unauthorized/walk-in/dependent-return reversal is rejected.
- Store receipts/refunds appear exactly once in existing gym financial summaries.
- Cairo period reporting includes returns of older invoices on return date.
  Calendar iteration across DST no longer omits the final day.
- Actual disabled/invalid users, Staff cost secrecy, branch isolation and
  owner-only count approval.
- A file-backed database survives backup/restore with attachments and partially
  acknowledged outbox IDs/states. Corrupt/missing attachments block unsafe restore.
- Real v8 backup copy upgrades to v9: every cell in all 21 existing tables is
  identical; integrity OK, no FK violations, all 86 pending operations preserved.
- UI at 1920/1366/1024/600 widths, AR/EN and Light/Dark: nine sections,
  barcode POS, confirmation/post/refresh, invoice details, actual refund and stock
  return, validation and product creation at compact width.
- Existing login → branch selection → all nine Store sidebar destinations.
- Arabic/English PDF uses shared Cairo/branding service and real filtered rows.

## Defects found and corrected during acceptance

1. Drift custom-query maps were immutable; staff cost-field filtering now uses
   defensive row copies.
2. Form controllers could be disposed during dialog exit animation; shared Store
   forms wait for route completion.
3. Detail refresh passed a Future-returning closure to setState; refresh now loads
   the Future separately and updates mounted dialog state synchronously.
4. A shared notification retained the originating context for a later rebuild.
   Motion configuration is now captured immediately; a regression test removes
   the originating widget while its notification remains visible.
5. Calendar iteration with 24-hour additions crossed Cairo DST incorrectly.
   Iteration now constructs each next calendar date.
6. Existing route-metadata tests assumed all routes were Staff-visible. Assertions
   now explicitly verify restricted Store routes and permitted sales/customer routes.
7. Sidebar/attendance goldens changed only because the approved Store navigation
   group was added. Differences were inspected before updating the affected baselines.

## Evidence locations

- Tests: `test/store_test.dart`, `store_persistence_test.dart`,
  `store_widget_test.dart`, `top_gym_notification_test.dart`.
- Windows runner: `integration_test/store_acceptance_test.dart`.
- Test/analyze/native logs and timings: `dist/.evidence/store-v9/`.
- Native captures: `dist/.evidence/store-v9/windows/`.
- Widget captures: `dist/.evidence/store-v9/widgets/`.
- PDF samples: `store-sales-ar.pdf`, `store-sales-en.pdf`.
- Migration: `migration-copy.json`.
- Live read-only integrity/runtime hashes: `preservation-final.json`.
- Source file/hash manifest versus pre-Store checkpoint: `changed-files.json`.

## Release/rollback and remaining verification

The user explicitly authorized installation after implementation. Permanent
release **1.0.36+20261125** is installed at `dist/TOP-GYM/TOP-GYM.exe` and was
launched from that exact path. Its responsive login screen was observed on
Windows. No real credentials were entered or synthetic live transactions created.
The existing database migrated from **8 to 9** on normal application startup.
All cells in all **21 historical tables** are identical to the pre-install
backup; this includes all **86 pending outbox IDs, payloads and states**.
Integrity is OK, foreign-key violations are zero, and the 16 new Store tables
contain no synthetic business data (only branch inventory locations are seeded).

Pre-Store verified DB backup:
`%TEMP%/top-gym-alpha/backups/pre-store-20261125-191939.sqlite`.
Source rollback:
`dist/.evidence/store-p0/source-before-store-20261125-191939.zip`.
The verified rollback of installed 1.0.35 is
`dist/.rollback/TOP-GYM-before-20261125-203926`.
The immediate pre-install database backup is
`%TEMP%/top-gym-alpha/backups/pre-store-1.0.36-20261125-203926.sqlite`.
Runtime and backup hashes are in `dist/TOP-GYM/release-manifest.json`.
Do not run an old v8 binary against the migrated database or restore the backup
over subsequent user transactions. Use a schema-compatible forward repair or
reviewed recovery preserving all subsequent records.

Physical USB scanner hardware and physical printer output require device
acceptance. Keyboard-scanner input, PDF generation/rendering and shared print
integration are implemented; no hardware result is invented. The native Windows
test is a Debug integration runner. Release startup, runtime hashes and live
migration/preservation were separately verified; the full transaction workflow
was deliberately exercised in isolated tests, not against real user data.

No hosted Supabase operation occurred. New Store operations are local pending
outbox records only; canonical hosted Store synchronization is outside this
offline release and must be implemented/approved before enabling it.

Batch/expiry/serial, scheduled installments, interest, PO, barcode-label printing
and formal inventory cost accounting remain explicitly excluded as documented
decisions, not nonfunctional buttons.

## Final run results

| Gate | Actual result | Time |
|---|---|---|
| Formatting | Changed Dart files formatted during implementation | Not separately timed |
| Flutter analysis | No issues | 6.5 s |
| Full Flutter suite | 190 passed, 4 optional skipped | 119.013 s command elapsed |
| Native Windows acceptance | Passed; isolated login/branch/Store navigation and transaction workflows | 92.112 s including debug build |
| Windows Release | Passed, 1.0.36+20261125 | 73.706 s (Flutter build 72.1 s) |
| Backup, rollback, runtime copy and hash checks | Passed, 25 runtime files | 2.192 s |
| Installed startup | Permanent executable responsive; login displayed | Observed 2026-11-25 20:40 Cairo |
| Real migration/data integrity | v8 to v9; 21 existing tables identical; 86 pending unchanged | Passed |

The four optional skips cover earlier migration-copy fixtures and hosted
Supabase credentials, not the current v8-to-v9 migration test. That migration
ran and passed. The first native debug build returned MSB8066 while another
test suite was running; a sequential retry succeeded without source changes.
No unverified root cause is asserted.

Final installation evidence:

- `dist/.evidence/store-v9/installed-data-integrity.json`
- `dist/.evidence/store-v9/install-manifest.json`
- `dist/.evidence/store-v9/installed-release-login.png`
- `dist/.evidence/store-v9/windows-release.log`
- `dist/.evidence/store-v9/rollback-runtime-hashes.json`

Files named `windows/installed-shell-*.png` are native integration-test shell
captures. The separately named `installed-release-login.png` is the actual
permanently installed Release screenshot. The application was left open at
login for the user; no user account, saved setting or pending sync record was reset.
