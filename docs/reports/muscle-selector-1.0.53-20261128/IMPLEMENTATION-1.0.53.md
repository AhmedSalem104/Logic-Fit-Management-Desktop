# Target muscle selector cleanup - 1.0.53

Date: 2026-11-28 (Africa/Cairo)

## Change

The workout-day editor no longer renders the full muscle catalog as inline FilterChips. It now shows a compact target-muscle summary (up to two selected names and a remainder count) and a single Choose Muscles action. That action opens a searchable, scrollable checkbox dialog over the actual muscle catalog. Selection only updates the current workout day and is saved through the existing program workflow.

Added Arabic and English labels for search, selection, empty results, and apply action. Added a widget regression that selects a muscle and verifies the compact editor at 1366, 1024 and 600 pixel widths.

## Changed source files

- `lib/features/programs/presentation/program_editor_dialog.dart`
- `lib/l10n/app_ar.arb`
- `lib/l10n/app_en.arb`
- `lib/l10n/message_index.json`
- `lib/l10n/message_dispatch.g.dart`
- `lib/l10n/generated/app_localizations.dart`
- `lib/l10n/generated/app_localizations_ar.dart`
- `lib/l10n/generated/app_localizations_en.dart`
- `test/program_plans_test.dart`
- `pubspec.yaml` (version 1.0.53+20261128)

No database/schema/business-rule/Supabase/outbox changes.

## Checks

- `flutter gen-l10n`: completed.
- `python tool/generate_message_dispatch.py`: completed.
- `dart format`: completed; no files required additional formatting after final edit.
- `flutter analyze --no-pub`: passed, no issues (8.3s).
- `flutter test test/program_plans_test.dart --no-pub`: passed, 12 tests. Existing PDF font fallback warnings appeared during PDF tests.
- `flutter build windows --release --no-pub --dart-define=TOP_GYM_ALPHA=true`: passed, 75.2s; 25 runtime files present.
- Built EXE SHA-256: `5448FA4E111071CB05AD225653BC155C35B1E8F1297CD7BF209D8AAAE370CBB2`.
- Built `data/app.so` SHA-256: `F5A13901533F7571986F0604AA02A89E452683CBAA016D551CF0BEDBCFF4DC82`.

## Installation state

- Installed version: `1.0.53+20261128` at `dist/TOP-GYM/TOP-GYM.exe`.
- The application opened from the permanent path as `Logic Fit` and responded (PID 36560); it was left open.
- All 25 runtime files match the validated Windows Release build. Executable SHA-256: `5448FA4E111071CB05AD225653BC155C35B1E8F1297CD7BF209D8AAAE370CBB2`.
- Rollback package: `C:\Users\B-SMART\Desktop\Managment system desktop\top_gym_app\dist\.rollback\TOP-GYM-before-1.0.53-20261128-233423` (30 files; rollback executable hash verified).
- Post-install SQLite check: schema 18, integrity `ok`, 0 foreign-key violations. Financial totals match the pre-install snapshot.
- Outbox: 110 pending operations; the exact operation identity/state fingerprint matches the pre-install snapshot. No sync, replay, or acknowledgement was performed.
- Additional workout/person rows appeared after the baseline while the app session was open (details in `database-verification-after-install.json`). They were preserved; their attribution is not established, so no records were reverted.
- Supabase Production was not touched and synchronization remains disabled.
- `flutter analyze` passed; focused tests passed (12); Windows Release build passed.
- Analysis took 8.3s and Windows build took 75.2s. Focused-test and install durations were not captured.
