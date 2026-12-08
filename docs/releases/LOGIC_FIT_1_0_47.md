# Logic Fit 1.0.47 — Training library media

Release date: 2026-11-28

## Changes

- Added Drift schema v17 source/license provenance and bilingual image curation
  notes for the local muscle, exercise, and food libraries.
- Imported 2,370 content-deduplicated images into the persistent user-data
  directory `%LOCALAPPDATA%\LogicFit\training-library`; no images are stored
  in the installed runtime.
- Linked anatomy maps to all 297 muscles, licensed images to 1,080 exercises,
  and licensed ingredient images to 298 food records.
- Added the exact RepDB start/peak pair for reverse-grip bent-over rows after
  rejecting identical duplicate source frames. Static or single-pose entries
  retain a single image and a bilingual explanation instead of a false ROM
  pair.
- Existing create/edit image-library workflows retain source, license,
  attribution, and credit metadata.

## Validation

- `dart format`: passed for changed Dart sources.
- `flutter analyze --no-pub`: passed, no issues.
- Training media tests: passed (3 tests).
- Training catalog CRUD, authorization, and rollback tests: passed (2 tests).
- Drift v16→v17 verified twice on a disposable copy; import replay was
  idempotent, business and financial data remained unchanged, and all 110
  pending outbox rows retained their exact digest.
- Real DB preservation comparison: passed. Existing non-audit rows and all
  prior audit rows were preserved; integer-minor financial totals were
  unchanged. The image import appended 4,045 audit events.
- Media audit: 2,370/2,370 files present with matching hashes and provenance;
  SQLite integrity passed and foreign-key check returned zero errors.
- Windows Release build: passed for 1.0.47+20261128.
- Installed and opened from the permanent `dist/TOP-GYM/TOP-GYM.exe` path; the
  visible staff-login window reported the Logic Fit title. The app was left open
  at login for the user.
- Library-page interaction was not verified in the live window because it
  opened at staff login; no credentials were entered. The catalog responsive
  widget test did not complete, so only the local data, media rendering inputs,
  repository tests, and startup are verified here.

Coverage details and exact unmet matches are in
`docs/test-reports/training-media-coverage-2026-11-28.json`.
