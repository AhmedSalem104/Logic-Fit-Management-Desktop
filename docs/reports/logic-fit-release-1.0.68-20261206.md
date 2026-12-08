# Logic Fit 1.0.68+20261206 release

- **Installed:** C:\Users\B-SMART\Desktop\Managment system desktop\top_gym_app\dist\TOP-GYM\TOP-GYM.exe; startup opened the Logic Fit window.
- **Build:** flutter build windows --release --no-pub --dart-define=TOP_GYM_ALPHA=true passed. Executable metadata is 1.0.68+20261206; all 25 runtime files matched the build by SHA-256 after startup.
- **Verification:** Flutter Analyze passed (0 issues); complete Flutter suite **377 passed, 12 skipped**; isolated Windows Acceptance **1 workflow passed**.
- **Skipped tests:** nine historical migration/media fixtures, one local Supabase environment, one isolated tenant-import fixture and one training-media fixture. They are not counted as passes and do not gate this no-schema/no-cloud release.
- **Profile:** one Windows Profile run after the IndexedStack candidate change is in docs/reports/profile-motion-2026-12-06-final-release.json. Candidate p95: Dashboard 36.798ms, Reports 29.474ms, record selection 30.555ms, hover 19.974ms; hover produced zero workspace-page builds. Lazy mounting was reverted after route/widget lifecycle test failures; this is candidate evidence, not a claim about the installed stack or stable 60 FPS.
- **Data safety:** pre-install backup C:\Users\B-SMART\AppData\Local\Temp\top-gym-alpha\backups\pre-install-1.0.68-20261206-212611.sqlite; runtime rollback C:\Users\B-SMART\Desktop\Managment system desktop\top_gym_app\dist\.rollback\TOP-GYM-before-1.0.68-20261206-212611 (30 files, hashes verified). Post-start: SQLite integrity ok, foreign-key violations 0, schema version 18, all 62 table fingerprints match, 206 members, 2 local staff accounts, and 125 pending outbox records unchanged.
- **Cloud/sync:** no Supabase activation, sync replay, schema migration or business-record modification.
- **Scope:** scoped release is installed. Full Assistant/Smart Sidebar functional/manual/offline acceptance remains incomplete in the master backlog; this report does not claim full product acceptance.
- **Evidence:** C:\Users\B-SMART\Desktop\Managment system desktop\top_gym_app\dist\.evidence\logic-fit-release-1.0.68-20261206.
