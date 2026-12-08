# Logic Fit Store — implemented decisions and operating flow

Date: 2026-11-25. The user delegated the open product decisions after the P0 audit.
This document resolves those decisions; the original Store specification remains unchanged.

## Daily flow

1. Select the authorized club branch using the existing authenticated session.
2. In **Store → Products**, create categories/products and their saleable SKUs.
   A simple product has one SKU; variants have independent attribute combinations,
   barcodes, approved prices, reorder levels and balances.
3. Create a supplier. Post a purchase with entered unit costs, optional shipping,
   actual manually confirmed payments and a due date for any outstanding amount.
   Only MAIN stock increases.
4. From Inventory, transfer stock from MAIN to RETAIL. This is one atomic,
   immediate transfer with equal opposite ledger entries.
5. Open Sales/POS, search or scan SKU/barcode + Enter, choose quantities and
   optional line/invoice discounts. Confirm the money actually received.
   Walk-in sales must be paid in full. Partial/deferred sales require a registered
   customer and one due date.
6. Open the posted invoice for its immutable lines, payment history, due amount,
   subsequent collection, attachment, PDF preview/save/print, return or audit log.
7. Returns reference the original remaining quantities and original discounted
   amounts. Choose actual manual refund, debt reduction and/or named-party credit.
   Customer returns enter RETAIL; damaged stock enters quarantine.
8. Inventory counts require an Owner, actual quantity, reason and unchanged
   stock revision. Counts and transfers have reviewable historical documents.
9. Follow Store overview, nine report categories, customer/supplier statements,
   and the existing club collection dashboard/report.

## Resolved rules

| Topic | Decision |
|---|---|
| Catalog ownership | Branch-scoped products, categories, parties and prices. SKU/barcode unique, case insensitive, within branch. Existing gym member-phone uniqueness remains global and unchanged. |
| Units | Whole quantities: piece, box, bottle or pack. No implicit unit conversion. A used SKU's unit cannot be changed. |
| Default locations | MAIN and RETAIL, created for existing and new branches. No fabricated opening quantities or prices. |
| Sale price | Approved current SKU price revalidated inside posting transaction; immutable invoice price/discount snapshots. A stale cart must be reviewed, not silently repriced. |
| Discounts | Authorized sellers, including Staff, may apply fixed or percentage discounts at line and invoice level. No negative/excess discount. |
| Money methods | Manually recorded Cash, Transfer or Wallet. No banking API, payment gateway or wallet connection. |
| Receivables | Named customer/supplier plus one valid due date; no interest, installment schedule or anonymous debt. |
| Supplier returns | Manual supplier refund, payable reduction or buyer credit; allocations must exactly equal returned line value. Choose actual MAIN/RETAIL source. Shipping is not automatically refunded. |
| Cost/profit | Latest purchase unit cost is a reference snapshot on sale. Profit is explicitly estimated; unknown-cost units are separately disclosed. No FIFO/weighted-average claim. Shipping remains separate. |
| Posted corrections | No direct posted-document deletion/edit. Returns are separate documents. Owner/Manager may reverse an incorrect collection/payment, with reason and a new due date, only for a named party and before dependent returns. Original money remains in history. Walk-in reversal is rejected; use the return workflow. |
| Attachments | Optional PNG/JPG/PDF ≤10 MB, signature checked, SHA-256 filenames outside EXE. An attachment failure never rolls back a committed invoice. |
| Deferred scope | Batch/expiry/serial, barcode-label printing, PO workflow, unit conversions, scheduled installments, interest and cloud Store processing are not enabled. |

## Authorization

| Action | Owner | Manager | Staff |
|---|---|---|---|
| Read products, sell, discounts, named customer accounts, collect customer debt | Yes | Yes | Yes |
| Catalog/prices/categories, purchases/suppliers, transfers, returns, Store financial reports | Yes | Yes | No |
| Approve stock counts | Yes | No | No |
| Reverse incorrect recorded payment | Yes | Yes | No |

Every sensitive repository call verifies the actual enabled account and branch
assignment. Owner can access all authorized existing branches; other users need
an explicit assignment. An inactive branch rejects mutations. UI flags are not
authorization. Staff results omit purchase-cost data.

## Financial formulas

- Line gross = quantity × unit price, in integer piasters.
- Line net = gross − line discount − allocated invoice discount.
- Invoice discount is applied after line discounts and allocated by deterministic
  largest remainder. BigInt intermediate arithmetic avoids multiplication overflow.
- Purchase total = net lines + shipping. Sale total = net lines.
- Outstanding = invoice total − valid actual collections/payments − consumed
  party credits − debt reductions from returns.
- Return value uses cumulative original-line allocation; repeated partial returns
  sum exactly to the original discounted line amount.
- Return settlement = actual refund + debt reduction + new party credit.
  Refunds cannot exceed money-backed value; credit-funded invoices cannot create
  fictitious cash refunds.
- Period net sales = invoices posted in period − returns posted in period,
  including returns of older invoices.
- Period net Store collections = valid customer collections − actual customer
  refunds in period. Supplier cash outflow is reported separately.
- Club net collections includes gym/session receipts and Store customer receipts,
  less valid gym/session and Store customer refunds, each once.
- Reversed incorrect payments are retained but excluded from valid-money views.
  Reversal is a correction of a recorded receipt, not evidence that cash was
  returned to a person.
- Main dashboard today's metrics ignore period filters. Period charts use Cairo
  calendar boundaries, including DST changes; calendar increments are not 24-hour
  arithmetic across a DST boundary.

## Architecture

Presentation uses the existing route registry, sidebar, localization, themes,
notification and PDF services. Store-specific forms and tables are shared.

`features/store/domain/store_rules.dart` contains validation, exact monetary
allocation and immutable posting inputs. `data/store_repository.dart` coordinates
authenticated use cases and atomic SQLite writes. Report/attachment extensions
are separate files. No duplicate authentication or networking service exists.

`StoreRepository._mutate` performs authorization, request-hash/idempotency check,
domain writes, shared audit, monotonically sequenced outbox and operation receipt
inside one Drift transaction. A retry of the same actor/branch/request returns
the existing result. Reusing its ID with a different request is rejected.

Schema **9** adds Store tables and read-only collection views without rebuilding
any existing gym table. Historical documents, lines, stock/money movements,
reversals, prices and idempotency receipts reject update/delete. Stock balances
are checked against the immutable ledger.

New `store.*` outbox operations remain pending. No Store RPC/cloud handler is
enabled, and this work does not send, acknowledge or clear any real outbox entry.

## Backup and release boundary

Database backups have a companion `<backup>.store-files` directory when files
are referenced. Restore validates hashes and preserves existing attachments before
the database swap. Restoring a partially acknowledged outbox preserves its exact
IDs/states; it does not acknowledge or resend anything.

The v8 database and installed 1.0.35 application were untouched during development.
The user subsequently explicitly authorized installation. Release 1.0.36 was
built once using the existing cache and installed at the permanent path after
verifying application closure, a consistent database backup and runtime rollback.
Startup applied the additive v9 migration. Integrity/FK checks passed, all 21 old
tables are identical, and all 86 pending outbox records are unchanged. See
`IMPLEMENTATION_AND_ACCEPTANCE.md` for exact evidence and rollback paths.

After v9 has accepted new Store transactions, do not launch the v8 binary against
that database or restore an old database as a shortcut. Use a compatible forward
repair, or separately authorized recovery that preserves subsequent records and
attachment files.
