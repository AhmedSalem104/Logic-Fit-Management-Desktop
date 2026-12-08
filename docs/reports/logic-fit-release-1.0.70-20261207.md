# Logic Fit release 1.0.70+20261207

Installed the scoped navigation and login-loading update on 2026-12-07.

- Removed the Recently Visited section from the sidebar and removed its obsolete sidebar label branch.
- Smoothed sidebar selection and route transitions with the shared ease-in-out curve; existing 240 ms selection and 280 ms route durations remain.
- Included the full-screen post-login preparation loader.
- Verification: Dart formatting passed; Flutter Analyze passed with 0 issues; 18 focused app-shell, sidebar, and motion tests passed.
- Windows Release build: passed in 88 seconds. Installed 25 runtime files from uild/windows/x64/runner/Release.
- Installed executable SHA-256: $exeHash.
- Startup smoke check: passed from the permanent path; Logic Fit window responded as version 1.0.70+20261207.
- Rollback copy: $rollbackuntime (30 files; all SHA-256 hashes matched before installation).
- Database check: configured Alpha SQLite integrity ok, 62 tables, 0 foreign-key violations. Counts did not change during startup verification.
- Sync Outbox: 125 pending operations before and after; no operation IDs, states, or attempt counts changed.
- No database backup was created because the update is presentation-only and adds no schema or business-data changes. Read-only database/outbox snapshots are stored alongside the rollback manifest.
- Full test suite and profile-mode measurements were not rerun; this visual-only change followed the focused-check path in AGENTS.md.

Installation path: $(Join-Path C:\Users\B-SMART\Desktop\Managment system desktop\top_gym_app\dist\TOP-GYM 'TOP-GYM.exe').