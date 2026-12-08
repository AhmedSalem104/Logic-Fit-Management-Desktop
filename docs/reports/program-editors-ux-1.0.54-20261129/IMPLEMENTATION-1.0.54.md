# Workout and Nutrition Plan Editors — 1.0.54

Date: 2026-11-29 (Africa/Cairo)

## User-facing changes

- Workout goal selection is now a dedicated, visually distinct section with six selectable goals, clear selected state, and a custom-goal field only when needed. Plan metadata is separated from the goal.
- The weekly workout schedule is clearer: training-day and rest-day actions are distinct, selected days can be copied, and each row has a direct delete action. Empty guidance, rest-day explanation, and day/exercise/set summary are visible. Day selection and exercise editing remain separate.
- Nutrition person details and current body measurements are separated, with independent save actions and guidance about measurement freshness.
- Calorie equations show their scientific name and kcal/day result directly. Formula and value substitution are expandable, and unavailable equations explain the missing measurement. Selecting an equation is visible through the card selection state.
- TDEE and goal context remain visible in the calorie-target workflow. Macro input mode uses responsive choice chips; the 4/4/9 calorie factors are explained. Meal totals show target, included, and remaining calories plus a compact macro comparison.
- Meal actions are labeled and the meal cards keep stable expansion state while their names are edited.
- Arabic and English labels were added for the new explanations and actions. The editor continues to use the current repositories and SQLite-backed records; no business calculations were changed.

## Files changed

- `lib/features/programs/presentation/program_editor_dialog.dart`
- `lib/l10n/app_ar.arb`
- `lib/l10n/app_en.arb`
- `lib/l10n/message_index.json`
- `lib/l10n/message_dispatch.g.dart`
- `lib/l10n/generated/app_localizations.dart`
- `lib/l10n/generated/app_localizations_ar.dart`
- `lib/l10n/generated/app_localizations_en.dart`
- `test/program_plans_test.dart`
- `pubspec.yaml` (version `1.0.54+20261129`)
- Permanent release metadata under `dist/TOP-GYM/`
- Evidence under `docs/reports/program-editors-ux-1.0.54-20261129/`

No schema, account, financial, attendance, outbox, or Supabase changes were made.

## Verification

- `python tool/generate_message_dispatch.py`: passed.
- `flutter gen-l10n`: passed.
- `dart format lib/features/programs/presentation/program_editor_dialog.dart test/program_plans_test.dart`: passed.
- `flutter analyze --no-pub`: passed with no issues (83.6 seconds).
- `flutter test test/program_plans_test.dart --no-pub`: 12 passed, 0 failed. The widget editor test covers 1366, 1024, and 600 px widths; equation selection/details, workout goal selection, schedule add/delete, and no overflow. PDF tests passed; the existing fixture emits a font fallback warning for a control glyph.
- `flutter build windows --release --no-pub --dart-define=TOP_GYM_ALPHA=true`: passed; version `1.0.54+20261129` (101.7 seconds).
- 25/25 runtime files in `dist/TOP-GYM` match the validated Release output.
- The installed app launched from the permanent path as `Logic Fit` and responded; it was left open (PID 26316).

## Data protection and rollback

- SQLite schema stayed at v18. The post-install snapshot matched all 62 tables and all row fingerprints; integrity is `ok`, foreign-key violations are 0.
- 205 members, 259 subscriptions, 251 payments, 3 refunds, and 434 attendance visits remain unchanged. Payment total remains 8,500,968 minor units; refunds remain 26,000 minor units.
- All 110 outbox operations remain pending with identical operation identities and states. No sync, replay, or acknowledgement was performed.
- Verified SQLite backup: `%TEMP%\\top-gym-alpha\\backups\\top_gym_alpha_pre_install_1.0.54_20261129-155617.sqlite` (SHA-256 is recorded in the release preparation evidence).
- Rollback bundle: `dist/.rollback/TOP-GYM-before-1.0.53-20261129-155617` (30 files; verified before replacement). Hash manifest is `rollback-manifest.json`.
- Hosted Supabase Production was not touched, and synchronization remains disabled.

## Timing

- Analysis: 83.6 seconds.
- Focused test command: 20.5 seconds wall time; 12 tests passed.
- Windows Release build: 101.7 seconds.
- Startup check: 8.17 seconds.
- Copy-only time was not isolated from hash validation and metadata work, so it is not estimated.

The first PowerShell metadata-hash helper encountered an unsupported .NET API after the runtime copy. The copy completed and its hashes were then independently verified with Python before startup; all runtime hashes and database checks passed.
