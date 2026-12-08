# Logic Fit Store — P0 audit and implementation plan

Date: 2026-11-25. Historical P0 snapshot, retained as migration evidence.

**Continuation:** The user subsequently delegated all open decisions. See
[resolved decisions and implemented flows](STORE_DECISIONS_AND_FLOWS.md) and
[implementation/acceptance evidence](IMPLEMENTATION_AND_ACCEPTANCE.md).
The Missing/Pending statuses below describe the P0 checkpoint, not the current
implementation. Installation remains separately gated by the Store specification.

Primary reference: `../اللى لسه محتاج تنفيذ/LOGIC_FIT_STORE_IMPLEMENTATION_SPEC.md`
(620 lines, revision 1.0, 24 November 2026).
SHA-256: `598F62898A250685D879872C989E23CEA2397ACC5B5357047A6D13B6B8218DB2`.
The source specification is preserved unchanged.

## Existing implementation: inspected, not assumed

| Area | Existing source | Finding and reuse |
|---|---|---|
| SQLite/Drift | `lib/data/local/app_database.dart`, `tables.dart` | Schema **8**, 21 tables. Members, subscriptions, payments, refunds, branches, sessions, audit and outbox exist. No Store tables or inventory ledger exist. |
| Authentication | `lib/security/local_auth_service.dart` | Existing enabled local accounts, PBKDF2, Owner/Manager/Staff. Reuse the actual authenticated ID; no second Store login. |
| Branch scope | `lib/features/branches/domain/branch_authorization_service.dart` | Owner accesses all branches; other accounts require assignments. Check every sensitive read/write and reject writes to inactive branches. |
| Navigation | `lib/app/navigation/app_route_registry.dart`, `lib/app/app_root.dart` | Registry exists, but shell also maps routes through `_Screen` and a switch. A new registry entry alone does not create a working screen. Update both and the localized label adapter. |
| Catalog | `lib/data/repositories/gym_repository.dart` | Membership packages/prices are subscription entities, not physical merchandise. Do not reuse their tables for SKU or inventory. |
| Money | `lib/domain/money_rules.dart`, `tables.dart` | Integer piasters; current methods Cash/Transfer. Existing discount helper covers one subscription discount, not two-level invoice allocation or cumulative returns. |
| Receipts | `Payments`, `Refunds`; sessions repository | Current payments belong to a subscription or session. Supplier settlement and inventory documents have different semantics. Do not silently attach store receipts to members/sessions. |
| Audit/outbox | `AuditLogs`, `SyncOutbox`; sessions `_record` | Reuse shared transactionally written audit/outbox with monotonically increasing sequence. Do not add a competing audit table or enable sync. |
| Reporting/printing | `gym_reports.dart`, `GymReport`, `LogicFitPrintService` | Reuse shared branded PDF pipeline. Store reports need their own typed datasets; do not disguise Store rows as membership/session reports. |
| Backup | `lib/data/local/database_backup_service.dart` | Currently validates up to schema 8 and copies SQLite only. Store migration must update the version gate; attachments require a manifest/hash-aware backup extension before attachments are enabled. |
| Tests | `sessions_test.dart`, `session_v8_migration_copy_test.dart`, reports/auth/branch tests | Existing patterns cover isolated databases, real-backup-copy migrations and UI workflows. Add dedicated Store tests; never make Store test transactions in the real database. |

## Verified rollback point

Read-only SQLite backup made using SQLite's backup API. No real row or outbox
state was changed. Source code was also archived before implementation.

- Evidence: `dist/.evidence/store-p0/checkpoint.json` and `baseline.json`.
- Real database: schema 8, **8 members, 1 staff account, 86 pending operations**.
- Integrity: `ok`; foreign-key violations: **0**.
- **21 tables compared, all rows identical** between source and snapshot.
- Database snapshot:
  `%TEMP%/top-gym-alpha/backups/pre-store-20261125-191939.sqlite`.
- Source checkpoint:
  `dist/.evidence/store-p0/source-before-store-20261125-191939.zip`.
- Installed **1.0.35+20261125** remains unchanged.

## Decisions requiring product approval

These are explicitly unresolved in the reference. They must not become inferred
financial permissions or accounting entries merely because a UI can be built.

| Decision | Concrete proposal | State |
|---|---|---|
| Supplier-return settlement | Recorded manual refund, reduction of supplier payable, or buyer credit at supplier; total allocations cannot exceed return value. Credit consumption is atomic and auditable. | Asked; pending answer |
| Store authorization | Owner/Manager manage catalog, purchasing, transfers, counts and returns; Staff sells, discounts and collects customer dues only, within authorized branches. Alternative: counts/returns owner-only. | Asked; pending answer |
| Estimated profit | Snapshot the latest recorded unit purchase cost at sale; label profit **estimated**, show shipping independently, and show unknown-cost lines explicitly instead of zero cost. | Asked; pending answer |

Safe scope defaults, clearly distinguished from approvals:

- Negative stock is rejected, as specified. No bypass or silent opening stock.
- Batch/expiry/serial tracking remains disabled until its lifecycle is approved.
- No payment gateway, wallet API, PO, installments, interest, FIFO or weighted
  average. Initially use existing manually recorded Cash/Transfer; an additional
  recorded wallet category requires an explicit method-policy decision.
- No cancellation of posted financial documents through ordinary edit/delete.
  Approved customer return paths are distinct from a future void workflow.
- Preserve global member-phone uniqueness. Supplier/customer contacts must not
  accidentally inherit the club-members uniqueness constraint.
- Store data must be explicitly branch-scoped. SKU uniqueness scope and shared
  catalog ownership must be recorded before schema finalization; global product
  changes must never be permitted through a branch-limited Manager implicitly.

## Proposed feature boundaries

```text
lib/features/store/
  domain/       typed quantities, discounts, invoice allocation, permissions
  application/  cart draft, operation IDs, use cases and state
  data/         migrations, repositories, aggregate/report queries
  presentation/ screens, dialogs and reusable store widgets
```

Presentation calls authenticated use cases/repositories; those validate the
actual enabled principal, branch, current balances and immutable document
snapshots inside one Drift transaction. The same transaction writes the posted
document, stock/money ledger, audit record, idempotency receipt and outbox.
UI loading flags are additional protection, never idempotency or authorization.

## Route plan: nine groups, no dead destinations

| Group | Functional routes | Access dependency |
|---|---|---|
| Store dashboard | `/store/dashboard` | Authorized branch, financial metrics role-filtered |
| Products | `/store/products`, detail/edit, categories | Read vs catalog management |
| Sales | `/store/sales`, `/store/pos`, invoice details | Sell/collect; no direct price override |
| Purchases | `/store/purchases`, create/details | Purchase authorization |
| Suppliers | `/store/suppliers`, account | Supplier/financial access |
| Inventory | `/store/inventory`, transfers, counts | Inventory/count authorization |
| Customers & accounts | `/store/customers`, settlements | Counterparty/collection authorization |
| Returns | `/store/sales-returns`, `/store/purchase-returns` | Return authorization; supplier path gated by approved settlement |
| Reports | `/store/reports` | Report/export authorization |

Expose only completed functional routes at each stage. Detail/edit/print are
modals or nested views, not duplicate primary navigation links. Sidebar colors,
motion, RTL/LTR and the existing route selection behavior remain shared.

## Migration and integrity plan

1. Start from verified schema 8 copy, never the installed live DB. First Store
   migration is **v9 if still the next version when implemented**.
2. Add catalog/categories/SKU/price-history, counterparty, location and ledger
   tables in reviewed versioned migrations. Avoid rebuilding existing populated
   membership/payment tables merely to fit merchandise into them.
3. Represent MAIN/RETAIL independently for each branch, with explicit branch
   ownership constraints. Seed locations only; never seed merchandise prices,
   stock, sales, receipts, customers or supplier balances.
4. Reuse existing audit/outbox. New operations remain pending, and are not
   acknowledged by a generic cloud receipt handler.
5. Define composite source/branch foreign keys, quantity/money checks, SKU and
   barcode unique indexes, source-document relationships and stable operation
   IDs. Do not permit ledger balance edits without source movements.
6. Migration acceptance compares every pre-existing column and row, financial
   totals, user accounts, outbox IDs/payloads/states and sequences. Additive new
   tables are expected; changes to old business rows are not.
7. Run fresh creation, v8 upgrade, restart, failed migration and backup/restore
   tests on copies. Validate `integrity_check` and foreign keys.
8. Attachments live outside `dist`, with content signatures, size/type limits,
   SHA-256, safe generated filenames, manifest and verified backup/restore.
9. A schema-9 database must not be blindly opened by the schema-8 rollback
   binary. Code rollback requires compatibility validation; never recover by
   restoring an older DB that drops newer transactions.

## Accounting design to verify before posting

- Store sale value, actual cash receipt, receivable and credit are distinct.
- Apply line discounts first, invoice discount second. Allocate invoice discount
  proportionally with deterministic remainder distribution in integer piasters.
- A partial return uses cumulative allocations from the original line snapshot
  so repeated partial returns eventually sum exactly to the original paid price.
- Customer cash refunds reduce actual cash receipts; a debt reduction or credit
  note does not masquerade as a cash refund.
- New collections reduce an existing receivable and do not create new sales.
- Shipping is one independent purchase amount, never added to SKU cost twice.
- Inventory transfers conserve total stock and generate no income or expense.
- Shared read-only financial summaries must identify the Store source and union
  each actual movement exactly once. Supplier outflows must not be mislabeled
  as member refunds or silently mixed with the existing net-collections formula.
- Posting commits before success/printing; print failure never re-posts an invoice.

## Implementation sequence and honest coverage

| Phase | Deliverable | Current result |
|---|---|---|
| P0 | Existing-system audit, decisions, routes, migration/test/rollback plan | **Completed** |
| P1 | Categories, products, simple/variant SKUs, prices, barcode, suppliers | Missing |
| P2 | Two locations, direct purchases/shipping, transfers, stock ledger | Missing |
| P3 | POS, two-level discounts, posted invoices, walk-in/customer credit | Missing |
| P4 | Collections, supplier payments, account statements, attachments | Missing |
| P5 | Customer returns, split settlement, damaged stock, counts | Missing; count/return permission decision pending |
| P6 | Supplier returns, report datasets and shared PDF | Missing; settlement/cost decisions pending |
| P7 | End-to-end/security/performance/migration/restore acceptance | Not run; implementation prerequisites missing |

No ST-01 through ST-21 screen is marked implemented based on this design.
No Store unit, widget, Windows build, stock or financial posting test has yet
run. This P0 documentation work does not require a Dart build or replacement
of the installed binary. The task-specific specification requires a later
explicit installation request and takes precedence over the routine automatic
installation default in AGENTS.md.
