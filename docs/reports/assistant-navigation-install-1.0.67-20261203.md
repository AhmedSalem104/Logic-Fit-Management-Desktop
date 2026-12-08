# Logic Fit 1.0.67 installation record — 2026-12-03

- **Installed version:** 1.0.67+20261201.
- **Permanent path:** `dist/TOP-GYM/TOP-GYM.exe`.
- **Build:** `flutter build windows --release --no-pub --dart-define=TOP_GYM_ALPHA=true` — passed in 87.76 seconds.
- **Runtime integrity:** all 25 files from the Release output matched the installed files by SHA-256; required executable, Flutter bundle, and plugin DLLs were present.
- **Startup:** the Logic Fit window opened from the permanent path. The process was left running for the user.
- **Database:** verified pre-install SQLite backup at `%TEMP%\top-gym-alpha\backups\pre-install-1.0.67-20261203-164751.sqlite`. After startup, SQLite integrity was `ok`, foreign-key violations were 0, schema version was 18, and all 62 table snapshots matched the backup. The Sync Outbox contained 125 pending rows and matched the pre-install snapshot; no operation was replayed or acknowledged. The database file hash was not read while the running app held the file; content equality was verified through read-only SQLite table fingerprints and row counts.
- **Rollback:** verified application bundle at `dist/.rollback/TOP-GYM-before-1.0.67-20261203-164909` (30 files, hashes matched before install).
- **Verification baseline:** final-source Flutter Analyze passed; Flutter tests reported 339 passed and 12 skipped; isolated Windows Debug Acceptance passed. The skips are listed in `docs/reports/profile-motion-2026-12-03-followup.json` and were not counted as passes. Profile measurements do not establish stable 60 FPS; see that report for measured limitations.
- **Cloud sync:** Supabase was not contacted and synchronization was not run.
- **Product scope:** this installation deploys the verified 1.0.67 source. It does not certify the full previously requested Assistant/Smart Sidebar acceptance checklist as complete; the existing implementation backlog remains authoritative for outstanding product requirements.
- **Evidence:** `dist/.evidence/assistant-navigation-install-20261203-164751/`.
