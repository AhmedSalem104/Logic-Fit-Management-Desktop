# Training and nutrition reference library

Logic Fit now has three independent workspace routes: Exercises, Muscles, and
Nutrition Foods. They share a feature module under
`lib/features/training_catalog/`, with a reusable responsive card index and
create/edit form. The repository owns query filtering, validation, permissions,
auditing, and transactional writes.

## Local schema

Drift v15 adds `training_muscles`, `training_exercises`, `training_foods`,
`legacy_import_batches`, and `legacy_import_mappings`. Exercise-to-muscle links
are foreign-key protected. Deleting a referenced muscle archives it so linked
exercise records remain valid. Unreferenced foods and exercises can be deleted.
Nutrition values are stored as numeric quantities per serving; prices and gym
accounting continue to use integer piasters.

Catalog permissions are `route.exercises.view`, `route.muscles.view`, and
`route.foods.view`, with separate create/edit/delete action permissions. Owner
and Manager roles receive the approved editing defaults; delete is Owner-only.
Repository operations re-check enabled-account authorization and write an audit
row in the same transaction. Catalog mutations remain local-only until
canonical cloud operations exist; they do not create unsupported outbox events.

## One-time tenant backup import

The owner-only import service accepts the supplied gzip JSON v3 format after
verifying its SHA-256 integrity field. It validates tenant and single-main-
branch scope, relationship integrity, one-visit-per-member-day, freeze limits,
price snapshots, and globally unique normalized phones before writing. It maps
the imported records to the local `MAIN` branch, generates new unique member
codes and QR tokens because the source codes are encrypted, and stores stable
source-to-target mappings for safe replay. Blank and historically invalid
Egyptian phone values are preserved and reported; they are never fabricated.

The import is one SQLite transaction and is idempotent by source fingerprint.
It does not add outbox operations, enable sync, connect to Supabase, replace
local accounts, or overwrite existing business records. A v14-to-v15 migration
was exercised on an online backup copy. The end-to-end validation checks prior
member/subscription/payment/refund/freeze/attendance rows, branch records,
financial snapshots, outbox payloads and states, SQLite integrity, and foreign
keys before and after import.

The source contains 251 per-subscription payment summaries and 274 raw payment
transaction rows. The raw event rows disagree with their summaries for 13
subscriptions. The importer therefore stores the summary amount-paid once per
subscription (excluding zero payments) to avoid duplicate or conflicting
collections. It records the mismatch count in the import audit and excludes
the raw event rows from the local payment ledger. This preserves the source
summary balances, but not the un-reconciled transaction-by-transaction detail;
resolve the source discrepancies separately before attempting to migrate that
detail.

The importer is local-only. Hosted Supabase Production and the existing outbox
are not modified. Imported rows will require a separately designed canonical
Development sync flow before they can be expected in cloud views.
