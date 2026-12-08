# Training Catalog Table UI — 2026-11-26

- Replaced the muscles, exercises, and foods card grids with responsive paginated tables; headers and cells are centered and row actions are in the final column.
- Reduced create/edit dialog widths and heights by catalog type. The dialog body scrolls within a fixed footer when required.
- No database, business-rule, synchronization, or production data changes.
- `dart format`: passed.
- `flutter analyze --no-pub`: passed, no issues.
- `flutter test --no-pub test/training_catalog_test.dart`: passed, 3 tests, including all three catalogs at 1366, 1024, and 600px and compact dialogs.
- Windows Release build: passed (`flutter build windows --release --no-pub --dart-define=TOP_GYM_ALPHA=true`, 65.6s), package version `1.0.44+20261126`.
- Build output: `build/windows/x64/runner/Release`.
- Build `TOP-GYM.exe` SHA-256: `FA41E2D408A802E3D41FD23095BAAE956563E514A21AD2884FF08CFDDE0866EC`.
- Build `data/app.so` SHA-256: `02072FDA2FF0D99A5E2F0769375896E8AA81243C9CB09E7946AFB8B8EEE1631B`.
- Installed at `dist/TOP-GYM/TOP-GYM.exe` after confirming the previous process had exited. The 30-file rollback bundle is `dist/.rollback/TOP-GYM-before-training-catalog-20261126_213006`; its file hashes were verified.
- All 25 files from the Windows Release output match the installed bundle. Installed `data/app.so` SHA-256: `02072FDA2FF0D99A5E2F0769375896E8AA81243C9CB09E7946AFB8B8EEE1631B`.
- Startup check from the permanent path passed: the `Logic Fit` window appeared and closed normally (exit code 0).
- SQLite remained schema v15 with integrity `ok` and zero foreign-key errors. Members, subscriptions, payments, refunds, attendance and training catalog counts were unchanged; valid payment and refund totals matched. All 109 pending outbox operations retained the same operation-ID/state digest. No Supabase activity occurred.
- Read-only before/after evidence: `%TEMP%\\top-gym-alpha\\backups\\top_gym_alpha_pre_training_catalog_install_20261126_212951.json` and `top_gym_alpha_post_training_catalog_install_20261126.json`.
