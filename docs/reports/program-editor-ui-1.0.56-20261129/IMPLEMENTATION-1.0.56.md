# Program editor UI update — 1.0.56+20261129

Date: 2026-11-29

## Changes

- Nutrition step 5 now shows Copy and Remove icon buttons on every meal row with localized tooltips; no overflow menu is needed.
- Nutrition totals now include an animated calorie progress bar and colored protein, carbohydrate, and fat target indicators. Values come from the existing quantity-based food nutrition calculation. An empty meal day shows zero actual intake; unavailable food nutrition remains unavailable and is not counted as zero.
- Workout step 3 now shows live weekly counts for training days, rest days, exercises, and sets. The selected-day editor includes muscle, exercise, set, warm-up, and cardio indicators. On wide windows, the schedule and selected-day editor sit side by side; at narrower widths they stack vertically.
- No business rules, SQLite schema, account data, outbox records, or Supabase configuration were changed.

## Verification

- `dart format lib/features/programs/presentation/program_editor_dialog.dart test/program_plans_test.dart`: passed (0.22 s; no formatting changes in the final run).
- `flutter analyze --no-pub`: passed, no issues (5.5 s).
- `flutter test test/program_plans_test.dart --no-pub --plain-name "program editors fit compact and desktop window widths"`: passed. Flutter reported `00:09 +1: All tests passed!`; exercises the workout and nutrition editors at 1366, 1024, and 600 pixel widths.
- `flutter build windows --release --no-pub --dart-define=TOP_GYM_ALPHA=true`: passed (82.7 s).
- Release bundle: 25 files, required Flutter runtime and `data/app.so` present. Product version `1.0.56+20261129`.
- Installed executable SHA-256: `1331F27059CF021E10A02CA8A6205A1C8548AEF99BA7BCA5B3098AEEC3216A0F`; installed runtime hashes match the release build.
- Startup check passed from the permanent installed path (PID 38084). The application was left running for the user.

## Data safety

Database: `%TEMP%\top-gym-alpha\top_gym_alpha.sqlite`.

Before/after startup: SQLite integrity `ok`; foreign-key violations `0`; members `205`; subscriptions `259`; payments `251`; attendance visits `434`; workout plans `2`; nutrition plans `0`.

Sync outbox remained unchanged: `116` operations, all `pending`. SHA-256 of sorted `(operation_id, state)` pairs before and after startup: `eb1424b6b302ac3df65c2c6f4e959a695a085ef2dadecce38c8f3d2122c3c5bc`.

## Rollback

Verified prior application bundle:
`dist/.rollback/TOP-GYM-before-1.0.56-20261129-171859`

Stable installation:
`dist/TOP-GYM/TOP-GYM.exe`
