# Logic Fit 1.0.52 — Implementation and installation report

Date: 2026-11-28 (Africa/Cairo)

## Delivered

- Sidebar route names and section headers now follow the selected AR/EN locale; Arabic mode shows Arabic labels rather than fixed English route labels.
- Workout plan step 3 now presents the weekly schedule as a responsive table, with day selection, reorder/copy/delete controls and the selected day's editor retained below it.
- Nutrition-calorie equation cards now expose the equation label, BMR/RMR result in kcal/day, formula, substituted input values, missing-input explanation, selected-law state, and the derivation/requirements for lean-mass-based equations.
- Added Arabic/English localization entries and updated the focused workflow test.
- No SQLite schema, business calculations, Supabase configuration, or synchronization state was changed.

## Changed files

- lib/app/localization/top_gym_text.dart
- lib/app/widgets/workspace_sidebar.dart
- lib/features/programs/presentation/program_editor_dialog.dart
- lib/l10n/app_ar.arb
- lib/l10n/app_en.arb
- lib/l10n/message_index.json
- lib/l10n/message_dispatch.g.dart
- lib/l10n/generated/app_localizations.dart
- lib/l10n/generated/app_localizations_ar.dart
- lib/l10n/generated/app_localizations_en.dart
- 	est/program_plans_test.dart
- pubspec.yaml (version 1.0.52+20261128)

## Verification

- dart format: passed on changed Dart sources.
- lutter analyze --no-pub: passed, no issues (5.4 seconds).
- lutter test test/program_plans_test.dart --no-pub: passed, 12 tests (15.9 seconds).
- lutter build windows --release --no-pub --dart-define=TOP_GYM_ALPHA=true: passed (77.9 seconds).
- Installed runtime: 25/25 build files have matching SHA-256 hashes.
- Startup: Logic Fit window opened from dist/TOP-GYM/TOP-GYM.exe (PID 39776); left open.

## Data safety

The installed app is using the existing Alpha SQLite database at %TEMP%\\top-gym-alpha\\top_gym_alpha.sqlite; it was not reset or migrated. Post-install read-only checks report schema 18, integrity_check=ok, zero foreign-key violations, and the same row count in all 62 tables as the pre-install baseline. Counts include 205 members, 259 subscriptions, 251 payments, 3 refunds and 434 attendance visits. Financial totals: valid payments 8,500,968 minor units and refunds 26,000 minor units.

The outbox still has 110 rows, all pending. No synchronization, replay, acknowledgement, or Supabase operation was performed. The retained baseline evidence permits count comparison; it does not contain a post-check operation-ID dump, so exact per-operation ID equality is not asserted here.

## Release and rollback

- Installed executable: dist/TOP-GYM/TOP-GYM.exe
- Version: 1.0.52+20261128
- Executable SHA-256: $exeHash
- App bundle SHA-256: $appHash
- Runtime bundle SHA-256: $runtimeHash
- Rollback bundle: dist/.rollback/TOP-GYM-before-1.0.52-20261128-231432 (30 files; verified before replacement)
- Permanent install metadata updated: dist/TOP-GYM/RELEASE_INFO.txt, INSTALL_VERIFICATION.json, elease-manifest.json

## Timing

Measured: analyzer 5.4s, focused tests 15.9s, Windows Release build 77.9s. Installation elapsed time was not captured in the retained command evidence.

## Remaining verification limits

No visual screenshot or manual click-through of each plan editor was captured in this installation pass. The installed executable launch, focused widget tests, analyzer, build, hashes, and read-only database checks were verified. Supabase remains disabled/unmodified.