# Edit Member: Windows Acceptance Record

Date: 2026-11-22 (Africa/Cairo)

## Isolated application run

- Built `TOP-GYM.exe` in Windows Release mode with the Alpha test-database switch enabled.
- Seeded a file-backed database under the current user's temporary directory with a synthetic owner and one synthetic member. No production member/account database was used.
- Launched the native Windows executable and authenticated as the isolated local owner.
- Navigated to Members, opened the row's More Actions menu, and selected Edit Member.
- Verified the profile values were loaded from the selected SQLite record and that the member code was read-only.
- Changed the profile name and saved. The dialog closed, the Arabic success notification appeared, and the Members row refreshed.
- Reopened Edit Member and verified the saved value. Made a second unsaved change, pressed Cancel, confirmed discard, then reopened and verified the saved value remained unchanged.
- Closed and relaunched the Windows executable against the same file-backed test database, logged in again, and confirmed the updated member was still present.
- Closed the app without leaving the dialog or test database in use.

The final Edit Member modal and the post-save Members row were captured from the real Windows application during this acceptance run. The modal screenshot is included in the task conversation. Automated tests additionally cover Save, Cancel, header close, Escape, discard confirmation, database rollback/retry, authorization denial, duplicate submission, and database restart.

## Data protection

The acceptance fixture was an isolated file under `%TEMP%\top-gym-edit-acceptance-20261121\`. No test operation targeted the existing Alpha database at `%TEMP%\top-gym-alpha\top_gym_alpha.sqlite`. Existing Alpha release directories were left untouched; `Release-03` remains available as the rollback build.

## Permanent release smoke test and local data integrity

- The permanent executable opened successfully to the staff sign-in screen. No real staff credentials were entered and no profile, subscription, payment, attendance, or financial operation was submitted from that window.
- On startup, the local Alpha SQLite database moved from schema version 5 to version 6 and the approved catalog/reason seed data appeared. The pre-release v5 backup remains untouched.
- Read-only comparison of the preserved pre-release backup and the migrated database found the same row counts in existing core tables: members 1, subscriptions 1, payments 2, attendance visits 1, local staff accounts 1, audit records 5, and outbox operations 5. Subscription final-price total remained 35,000 minor units; payments remained 55,000 minor units; refunds and adjustments remained zero. Existing member, subscription, payment, attendance, audit, outbox, and staff-account rows were unchanged across shared columns.
- New schema/catalog data: six membership types, twelve plan prices, and three predefined attendance override reasons.
- SQLite `quick_check` returned `ok`; `foreign_key_check` returned zero violations.
- A consistent post-migration checkpoint was created at `C:\Users\B-SMART\AppData\Local\TOP-GYM\preservation\post-migration-20261122-001912.sqlite`. The pre-release rollback copy remains at `C:\Users\B-SMART\AppData\Local\TOP-GYM\preservation\pre-release-20261121-222928.sqlite`.
