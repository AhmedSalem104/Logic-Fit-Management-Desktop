# Permanent deletion for workout and nutrition plans ? 1.0.55+20261129

Date: 2026-11-29 (Africa/Cairo)

## Behavior

- Added separate permanent-delete permissions for workout and nutrition plans. They are not granted to manager/staff by default; an owner can delegate each through the existing per-user checkbox matrix. The domain repository enforces the permission and active branch.
- Added a visible trash action to each authorized plan row. Confirmation identifies the plan and person and warns that all plan versions and dependent schedule/exercise or meal/food rows will be removed irreversibly. Repeated deletes are disabled while one deletion is pending.
- Each delete is one SQLite transaction: an audit record containing prior plan identity/version/status is inserted, then the root plan row is deleted. Existing cascade relationships remove plan versions and their dependent rows. The person, member, subscriptions, attendance, and financial data remain intact. The programs feature remains local-only; no outbox or Supabase operation is emitted.

## Files changed

- lib/features/programs/data/program_repository.dart
- lib/features/programs/presentation/program_management_screen.dart
- lib/security/app_permission_catalog.dart
- lib/features/users_access/presentation/user_permission_matrix.dart
- lib/l10n/app_ar.arb, lib/l10n/app_en.arb, lib/l10n/message_index.json, generated localization files
- test/program_plans_test.dart
- pubspec.yaml (version 1.0.55+20261129)

No schema migration was needed.

## Verification

- dart format: PASS.
- flutter analyze --no-pub: PASS, no issues (16.5 s).
- flutter test test/program_plans_test.dart --no-pub: PASS, 15 tests. Existing PDF fixture logs a font-fallback warning for a control glyph; PDF assertions pass.
- Windows Release build: PASS (94.3 s). ProductVersion 1.0.55+20261129.
- Installed runtime: 25/25 files match validated Release build; EXE SHA-256 404c3f80366db6859577c1447c63f9b797f942f4e12dab73e7c7d80b9de98ede.
- Startup: Logic Fit opened and responded from permanent path (PID 32432); left open.

## Data protection

- Verified backup: C:\Users\B-SMART\AppData\Local\Temp\top-gym-alpha\backups\top_gym_alpha_pre_install_1.0.55_20261129-163640.sqlite (SHA-256 38ba9c4bb4d0fda50f0c3d37290d9270587d926a033f3b79f2ebf1c8f8355c87).
- SQLite schema 18; integrity ok; foreign-key violations 0; all 62 table fingerprints match before/after install.
- Existing outbox remains {'pending': 110}. No sync, replay, or acknowledgement occurred. Supabase Production was not touched.
- Rollback bundle: C:\Users\B-SMART\Desktop\Managment system desktop\top_gym_app\dist\.rollback\TOP-GYM-before-1.0.54-20261129-163748 (30 files; SHA-256 9925aa7dd4cc74bafe0a4a6d7ff91109b5e9d5fe5910f7d53d9d1a9cc68a6713).
