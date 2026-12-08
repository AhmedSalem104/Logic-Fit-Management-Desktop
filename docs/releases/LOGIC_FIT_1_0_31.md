# Logic Fit 1.0.31 — Reference workspace header correction

## Verified design difference

The 1.0.30 header kept the staff name at the RTL leading edge and grouped the
branch selector with left-side utilities. The approved reference
`Screenshot 2026-11-25 131256.png` instead places the branch at the right, live
sync state centrally, and language/theme/refresh/logout controls at the left.

## Change

- Added reusable `WorkspaceHeader` with three balanced zones. The branch picker
  stays at the RTL leading edge; the employee remains accessible by a tooltip
  and semantic label beside it. No duplicated logo.
- Sync status is centered at desktop widths and still uses actual pending/error
  state and the existing diagnostic dialog. No sync behavior is changed.
- Explicit AR/EN and Light/Dark compact groups, refresh and restrained logout
  button. Existing callbacks and saved-preference handling are preserved.
- Header height is 56px with centralized 36px action / 18px icon metrics; the
  sidebar brand divider follows the same height. Accessible text scaling grows
  both consistently. Layout responds to actual content width after sidebar
  expansion rather than whole-window width.
- Compact windows retain all actions with single language/theme toggle buttons;
  branch and sync details remain accessible. No horizontal page overflow.
- Dynamic branding, RTL/LTR, dark/light themes and motion settings are preserved.

## Changed implementation files

- `lib/app/widgets/workspace_header.dart`
- `lib/app/app_root.dart`
- `lib/app/theme/top_gym_theme.dart`
- `pubspec.yaml`
- `test/shell_chrome_visual_test.dart`
- `test/app_shell_test.dart`
- `integration_test/header_acceptance_test.dart`
- Intentional header screenshot baselines used by shell/attendance tests.

## Validation and installation evidence

Evidence root: `dist/.staging/header-1.0.31-evidence/`.
`before/header-1366.png` preserves the prior installed layout. `widgets/` and
`windows/` hold new full-shell screenshots at 1920/1366/1024 expanded and
collapsed, 1024 dark with 1.8x text, and 600/400 compact dark.

The seven relevant widget tests passed their final normal comparisons. The
initial expected-name assertion was adapted to the staff tooltip/semantic
presentation; authentication and branch persistence assertions remain intact.
Final static analysis reports no issues. Native acceptance and Release/install
results are recorded in their command logs, timing JSON and the permanent
`dist/TOP-GYM/release-manifest.json` only after actual verification.

No SQLite schema or business-rule changes. No Supabase access or activation.
The installer backs up and compares every real table before/after replacement,
preserves the complete previous runtime, and verifies an isolated launch at the
same permanent executable path. The latest actual outbox count is recorded at
installation; it is not assumed to equal an earlier task's count.

## Installed and verified — 2026-11-25

Version `1.0.31+20261125` is installed at `dist/TOP-GYM/TOP-GYM.exe`.
All 25 runtime files match staging. The stage and permanent executable each
opened visibly against separate empty SQLite databases and closed normally.
The first hidden staging launch was not counted as visual verification; its
isolated process received a normal window-close request, and the visible launch
was then verified. No application was force-killed.

The native test initially assumed Windows system mode was light. It now sets a
known light baseline through the existing theme control before checking dark
mode. The final native run passes and captures both themes, expanded/collapsed
navigation, text scaling and all requested widths.

After installed startup, all 18 real tables still match the consistent backup:
eight members, one account, **72 pending outbox operations**, SQLite integrity
`ok`, zero FK violations, schema v7. The application is left closed.

Rollback: `dist/.rollback/TOP-GYM-before-20261125-141734` (1.0.30).
Database backup:
`%TEMP%/top-gym-alpha/backups/top_gym_alpha_pre_1.0.31_20261125-141734.sqlite`.
With the app closed, `stage-install.ps1 -Mode Rollback` restores the former
runtime only; it never replaces the live database with test data.

Measured final wall times: analysis 12.216s, seven widget tests 37.731s, native
Windows acceptance including Debug compilation 58.073s, Windows Release
105.129s, backup/copy/hash/database installation gate 2.473s. Audit, implementation
and interactive smoke phases were not separately timed. No new cloud or printer
verification was performed for this presentation-only update.
