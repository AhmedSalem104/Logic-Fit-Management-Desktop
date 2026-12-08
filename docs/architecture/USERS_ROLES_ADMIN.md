# Users, Roles and Administration

This document records the current local-first implementation of the Users &
Access module against `LOGIC_FIT_USERS_ROLES_ADMIN_IMPLEMENTATION.md` (2026-11-24).
It does not claim server-grade security for a local SQLite database.

## Current architecture

- Authentication and account lifecycle: `lib/security/local_auth_service.dart`.
- Owner-only account administration: `lib/features/users_access/data/users_access_repository.dart`.
- Responsive Users & Access workspace: `lib/features/users_access/presentation/users_access_screen.dart`.
- Own-profile and password dialogs: `lib/features/users_access/presentation/user_security_dialogs.dart`.
- Route visibility and session/branch revalidation: `lib/app/app_root.dart` and the centralized route registry.
- Persistent local account fields: Drift `LocalStaffAccounts` table.

The user-access repository returns a safe projection. Password hashes, salts,
lockout counters and other credential material do not leave its data boundary.
Account mutations re-check the actor's current enabled owner role from SQLite
and write the account/branch changes and audit events in the same transaction.
Disabling is used instead of hard deletion. A password reset generates a
cryptographically random temporary password, displays it once to the owner,
and requires a password change before normal use. Passwords are not sent by
email or WhatsApp and are never included in audit payloads.

The persisted password format remains PBKDF2-HMAC-SHA256 with a per-account
salt and stored iteration count, preserving existing credentials. Verification
uses a constant-time byte comparison. A fixed known-answer compatibility test
protects the persisted hash format from accidental changes.

## Resolved role baseline

The current database has the established roles `owner`, `manager`, and `staff`.
This implementation preserves those roles rather than silently creating the
spec's proposed cashier, reception, warehouse, auditor or branch-manager roles.

| Capability | Owner | Manager | Staff |
| --- | --- | --- | --- |
| Manage users, assignments and account status | Yes | No | No |
| Reset manager/staff temporary password | Yes | No | No |
| Manage finance (existing `StaffRole` contract) | Yes | Yes | No |
| Access branches | All active branches | Explicit active grants | Explicit active grants |
| Self-service profile/password | Own account | Own account | Own account |

The role matrix in the UI is explanatory and read-only. No per-user permission
exceptions or new privileged role definitions are exposed before a business
owner approves the final matrix. Branch `section` remains classification only.
The existing global phone uniqueness behavior for members is unchanged; user
contact phones are optional and are not repurposed as login identifiers.

## Bootstrap and login

First-owner bootstrap is offered only when the local account table is empty.
The bootstrap transaction creates exactly one owner, records an audit event and
prevents concurrent duplicate initialization. If any account already exists,
bootstrap is not reopened. Login uses the existing username and local password
verification flow, safe failure responses, rate limiting, optional branch
selection, and a forced password change for accounts issued a temporary
credential. One authorized branch opens automatically; multiple grants show
the branch selector. Current account role/enabled state and branch grants are
revalidated while the shell is active.

## Database migration

Drift schema 10 is a forward-only, add-column migration from schema 9. It adds
nullable `phone`, `must_change_password` (default false), and nullable
`last_sign_in_at` to `local_staff_accounts`. Existing account IDs, credentials,
members, subscriptions, payments, refunds and outbox rows are not rewritten.
The migration checks existing columns before adding each field, so partially
applied upgrades can resume safely.

Migration acceptance is covered by `test/local_staff_v10_migration_copy_test.dart`.
It runs only on a disposable copy of a verified v9 backup and compares database
integrity, foreign keys, business row counts/totals, and a digest of every
outbox operation before and after.

## UI and design-system rules

The screen uses the app's localized AR/EN copy, RTL/LTR direction, theme and
semantic color tokens, shared dialog/input/button components, compact filter
controls and responsive table-to-card layout. Account creation/editing is
grouped into identity, role/branch access and status. Destructive state changes
require confirmation. The audit tab shows actor, event, branch and time without
rendering credential material. Loading, empty, failure and narrow-width states
are implemented in the screen rather than represented by demo data.

## Deliberate limits and remaining decisions

- There is no owner self-reset or emergency recovery path in this module. If
  the last owner loses access, do not reopen public bootstrap or edit SQLite
  credentials manually; use a separately approved and tested offline recovery
  procedure.
- The owner is protected from ordinary user-management edits and resets. A
  second-owner creation/transfer workflow remains subject to the approved
  owner-transfer policy.
- Granular permission overrides, additional role presets, manager provisioning,
  and final permissions for refunds, returns, stock adjustment, audit exports
  and destructive actions remain unapproved and are not enabled here.
- Emergency first-owner recovery and the owner-transfer workflow are not
  implemented; recovery must not be inferred from an empty owner list.
- Local role checks protect application write paths but are not equivalent to
  PostgreSQL RLS. A person with operating-system access to the SQLite file can
  bypass app-level checks. Protect the Windows account, filesystem, backups and
  device storage accordingly.
- Supabase is not configured or activated by this module. No hosted migration
  or synchronization operation is performed.

## Verification evidence

Current focused checks:

- `flutter analyze --no-pub` — passed.
- Auth, users/access, branch authorization/context/login and app-shell tests —
  27 passed.
- Schema 9-to-10 migration on a disposable copy — passed; integrity check was
  `ok`, foreign-key violations were zero, and account/business/outbox snapshots
  matched.

Windows build/install evidence is recorded separately for each installed
version under `dist/.evidence/` and must not be inferred from these tests.

## Installed build record

- Version `1.0.38+20261126` is installed at `dist/TOP-GYM/TOP-GYM.exe`.
- Release build passed and the installed executable was launched successfully;
  it showed the Logic Fit window and exited through a normal close.
- The live SQLite database was deliberately not opened during smoke testing so
  overdue attendance visits were not reconciled as a side effect of deployment.
  It remains at schema 9 and matches the pre-install backup across all 37
  tables; 99 pending outbox operations are unchanged.
- The v9-to-v10 migration is verified on a disposable copy. The next normal
  startup with the installed binary will apply the additive migration.
- Detailed evidence and hashes: `dist/.evidence/users-admin-20261126-132316/`.
