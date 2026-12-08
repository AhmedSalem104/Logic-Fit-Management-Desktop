# Logic Fit 1.0.44+20261126

- Installed at `dist/TOP-GYM/TOP-GYM.exe` on 2026-11-26.
- Local SQLite advanced from schema v14 to v15 after a verified backup.
- Imported 197 members, 251 subscriptions, 244 nonzero payment-summary rows, 3 freezes and 424 attendance visits.
- Added the local CRUD catalogs for 297 muscles, 367 foods and 1,138 exercises.
- Existing records, branch setup, users, settings, audit history, financial totals and 109 pending outbox rows were verified preserved.
- Source summary and raw payment transactions disagreed for 13 subscriptions. Import used the per-subscription payment summary once and recorded the discrepancy, avoiding duplicate collections.
- Photo selection/edit/removal is available in the member edit dialog, staff create/edit dialog and own-profile dialog; this runtime includes those controls.
- No hosted Supabase migration or synchronization was performed.
- Rollback runtime: `dist/.rollback/TOP-GYM-before-1.0.44_20261126_205221`.
- Database backup and verification snapshot are under `%TEMP%\\top-gym-alpha\\backups`.
- Flutter analysis: passed. Focused UI/domain tests: 35 passed, 2 skipped. Isolated import/migration checks: passed. Windows Release build: passed.

- Installed executable startup check from the permanent path passed; window was visible and closed normally (exit code 0).
- Post-start SQLite integrity and foreign-key checks passed; prior records, settings, branches, photos, financial totals and all 109 outbox rows matched the pre-migration baseline.
- Stable executable SHA-256: FA41E2D408A802E3D41FD23095BAAE956563E514A21AD2884FF08CFDDE0866EC.
