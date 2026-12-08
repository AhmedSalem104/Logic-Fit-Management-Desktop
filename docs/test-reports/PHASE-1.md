# Phase 1 — domain and local database foundation

## Delivered

- Drift schema version 1 with members, approved plan catalog, subscription snapshots, receipts, refunds, adjustments, freezes, attendance reasons and visits, audit records, sync outbox, and app settings.
- Native database setup uses application documents storage, foreign-key enforcement, and SQLite WAL. Date-only business values persist as ISO `YYYY-MM-DD` text; event timestamps remain UTC DateTime values.
- Seeded only Gym Only (35000 piasters) and Gym + Cardio (40000 piasters), insert-if-absent so later catalog changes are not overwritten.
- Repository operations for member creation/edit/archive; subscriptions, renewal, discount and advance payment; installments; refund; void and atomic replacement; waiver/charge adjustments; cancellation/restoration; freezes/cancellation; check-in; manual/automatic checkout; due-visit reconciliation; and outstanding balance calculation.
- Business mutations append actor/action/state audit entries and versioned JSON outbox operations with SHA-256 payload hash and monotonic local sequence in the same transaction.
- Calendar month clipping, Cairo business-date helper, amount/percent integer-piaster rules, one-visit-per-date uniqueness, 3-lifetime-freeze limit, approval-reason lookup enforcement, and 60-minute auto-close timestamp are implemented.
- RTL/theme token foundation is present; no production dashboard, members, or attendance screen was added.

## Verification

- `dart run build_runner build`: exit 0; Drift and other builders generated successfully.
- `dart format lib test`: exit 0; final run formatted 13 files with 0 changes.
- `flutter analyze`: exit 0 — `No issues found!`.
- `flutter test`: exit 0 — `All tests passed!`, 15 tests covering calendar boundaries, Cairo date, pricing, initial schema/foreign keys, plan seeds, payment/refund/adjustment accounting, over-refund rejection, atomic receipt replacement, lifetime freezes, duplicate daily attendance, auto/manual checkout, cancellation effective time, and unapproved reason rejection.
- `flutter build web --release`: exit 0 — `Built build\web`.
- `flutter build windows`: exit 1 before compilation — Flutter requires Windows Developer Mode for plugin symlink support. `flutter doctor -v` sees Visual Studio Build Tools 2019 and Windows SDK 10.0.19041.0.

## Not complete / material limits

- Local staff account provisioning, credential hashing, login, lockout, session, and permission enforcement are not implemented. Sensitive repository APIs still use an authorization flag; it is not a production security boundary. The specification leaves local account provisioning/recovery open, and no default credentials were created. Do not expose financial actions until this is replaced with authenticated staff principals and server-independent permission checks.
- Scheduled background polling and startup invocation for `closeDueVisits` remain to be wired in the attendance phase. The repository's transactional, idempotent close operation is implemented and tested.
- Sync transport/auth/device enrollment, cloud idempotency, backup/restore, and production installer are not in this phase. No Supabase project was contacted.
- The reason lookup intentionally has no approved values until the proposed catalog receives approval. Cairo font file and production logo were absent from the provided archive.
- Tests use SQLite in-memory for deterministic repository checks; a Windows filesystem upgrade/restore drill remains for the packaging phase. Schema version 1 was tested from a fresh database; no earlier project database exists to exercise an upgrade migration.

## Rollback / migration

This is the initial local schema, version 1. No upgrade migration has been applied to user data. Future schema changes must increment `schemaVersion`, add explicit upgrade steps, and include an upgrade test from a preserved prior-version fixture. The current rollback is to remove the new unshipped project; do not replace an installed database file as an upgrade method.
