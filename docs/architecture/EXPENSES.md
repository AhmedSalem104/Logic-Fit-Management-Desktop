# Expenses Ledger

Expenses are recorded in the local SQLite ledger introduced by Drift schema
version 12. Each row is scoped to the selected branch and stores the original
amount in integer piasters, payment method (`cash` or `transfer`), expense time,
description, optional notes, staff attribution, and optimistic row version.

Create, edit, and void operations run in one SQLite transaction with their
audit entry and ordered sync-outbox event. The operation ID on creation is an
idempotency key. Editing uses a row-version check. Financial deletion is a
soft void with a required reason; a voided record remains immutable and is
excluded from current expense and net-cash-flow totals.

Owner and Manager receive expense-view and mutation permissions by default.
Staff do not receive expense access by default. The route is permission gated,
and `ExpensesRepository` independently checks the authenticated principal,
the selected branch assignment, and the requested operation permission.

Dashboard net cash flow is:

```text
valid cash/transfer/wallet receipts
- valid refunds
- non-voided expenses
```

Period analytics use Cairo business-day boundaries. The shared Reports module
contains an Expenses report and uses the same PDF preview/export service as the
other reports. Expense rows are not subscription debts and do not create
memberships or attendance visits.

Migration 11→12 only adds the expense ledger and indexes. It does not rewrite
existing members, subscriptions, payments, attendance, audit rows, or outbox
items. The migration test opens a disposable file-backed database copy and
compares existing records and outbox operation hashes before and after.

Supabase Production and synchronization configuration are unchanged. Expense
operations are durably queued locally; cloud processing remains outside this
feature's verified scope and must not be reported as synchronized.
