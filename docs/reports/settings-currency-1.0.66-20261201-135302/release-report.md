# Logic Fit 1.0.66 — Settings layout and global number formatting

Date: 2026-12-01

The Settings forms now use shared external labels and consistent spacing: 8px between labels and controls, at least 16px between fields, 24px between sections, 20px card padding, and 48px controls. Duplicate section headings/descriptions were removed, and switch rows share a consistent alignment pattern. The Settings tabs retain their existing fields, actions, and logic.

A shared presentation formatter now handles EGP with grouping and exactly two decimals, including negative and zero values; distinguishes missing values; groups large non-financial values without adding decimals; localizes Arabic digits/input parsing; keeps editable-money cursor behavior; and provides print-safe values for reports/PDF. Display-only formatting does not change stored values, calculations, or payloads.

Checks passed: `dart format` on changed Dart files, `flutter analyze --no-pub` (0 issues), a focused 58-test batch, the program compact-width test, and the nutrition PDF snapshot test. Settings widget checks cover 1366, 1024, and 600px layouts, English direction, and theme changes. Windows Release build passed in 108 seconds.

Installed at `dist/TOP-GYM/TOP-GYM.exe` as `1.0.66+20261201`. Build files matched by SHA-256; startup opened the Logic Fit window and it was left open for the user. Rollback: `dist/.rollback/TOP-GYM-before-20261201-135409` (30 files, hashes verified).

SQLite was checked read-only immediately after installation: 62 table counts and row hashes matched the pre-install baseline; `integrity_check` returned `ok`; foreign-key violations were 0. All 123 Outbox operation IDs, states, and sequences matched; all remain pending, with max sequence 123. No database schema/data change, Supabase operation, or synchronization was performed.

Timing: analysis 14s; focused 58-test batch 58s; Windows build 108s; installed startup check 6.1s. Audit/implementation and aggregate formatting time were not separately measured.
