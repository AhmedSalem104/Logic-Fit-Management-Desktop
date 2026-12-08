# Logic Fit 1.0.46 — Training catalog visibility fix

- **Issue:** the Muscles, Exercises, and Foods screens opened as blank content even though their SQLite records and permissions were present.
- **Verified root cause:** new image-library localization keys had been added to the ARB files, but the generated message dispatcher was stale. Resolving `trainingImageLibrary` raised `ArgumentError: Unknown localized message`, preventing the catalog screen from building.
- **Fix:** regenerated `lib/l10n/message_dispatch.g.dart`; updated `tool/generate_message_dispatch.py` so named placeholders are dispatched in the generated argument order; strengthened `test/localization_acceptance_test.dart` to resolve every ARB string in Arabic and English.
- **Version:** `1.0.46+20261127`.
- **Validation:** `flutter analyze --no-pub` passed; localization dispatch test passed; training catalog CRUD test passed; a widget repro using a read-only copy of the existing Alpha SQLite database displayed the populated table (297 muscles). Windows Release build passed. An existing broader responsive catalog widget test did not settle in the interactive run and is recorded as incomplete.
- **Installation:** updated the existing `dist/TOP-GYM/TOP-GYM.exe`; all 25 runtime files matched the build. Visible staff login window opened from the permanent path. The live catalog pages were not navigated because the app was left at login; populated catalog screen rendering was verified in the isolated widget reproduction.
- **Data safety:** SQLite schema remained 16; integrity `ok`; zero foreign-key errors; all table counts and financial aggregates unchanged across startup. All 110 pending Outbox operation IDs, states, and ordering remain unchanged. Supabase was not accessed.
- **Rollback:** `dist/.rollback/TOP-GYM-before-training-catalog-localization-20261127-015044/runtime` (30 files, SHA-256 verified).
