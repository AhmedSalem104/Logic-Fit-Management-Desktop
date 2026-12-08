# Logic Fit release 1.0.71 — 2026-12-07

- Smooth post-login loading transition: 240 ms opacity fade on entry and exit, subtle scale transition, input remains blocked through the fade, and reduced-motion preference is respected.
- Verification: `dart format` passed; `flutter analyze --no-pub` passed with 0 issues; `flutter test --no-pub test/app_shell_test.dart` passed all 6 tests; Windows Release build passed.
- Installed runtime: all 25 build files matched by SHA-256. `TOP-GYM.exe` SHA-256: `DE2D86EAA7E6B22FAA4AA0069A7589B35B143FF6AFBCA4C67C0C71E61D681753`.
- Startup smoke: process PID 23768 displayed `Logic Fit`, responded after launch, and reported version `1.0.71+20261207`. It was no longer running at the final process check.
- Rollback: `dist/.rollback/TOP-GYM-before-20261207-142344` contains the previous `1.0.70+20261207` runtime; all 30 files were hash-verified before installation.
- Data integrity: SQLite `integrity_check=ok`, 0 foreign-key violations, 62 tables with no row-count changes. All 125 pending Sync Outbox entries and their states/attempts are unchanged.
- No database backup was created because this release changes presentation/loading behavior only; a read-only baseline and verified application rollback bundle were captured.
