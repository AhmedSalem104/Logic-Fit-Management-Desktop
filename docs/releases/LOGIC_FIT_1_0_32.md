# Logic Fit 1.0.32 — shared shell motion and direct camera

## Scope

References: `Screenshot 2026-11-25 143705.png` (Admin Dashboard shell) and
`Screenshot 2026-11-25 144701.png` (approved Settings layout).
The Settings cards and all page interiors are preserved. The shell uses the
saved dynamic identity, so the reference blue is not forced onto another preset.

## Implementation

- Extracted the single shared sidebar into `workspace_sidebar.dart`.
- One 300ms `easeInOutCubic` progress value controls sidebar width and label
  opacity. Fixed section slots and row heights prevent vertical icon jumps.
  Labels keep their expanded layout behind a clip. Icons retain their elements.
- Section underlines and separators remain. One selected route is driven by
  the existing route registry and existing role restrictions.
- Shared language/theme controls use a sliding thumb with stable physical
  ordering. Utility layout does not switch halfway through sidebar animation.
- Existing authenticated shell, selected branch, page state, search and scroll
  remain owned by their existing providers/widgets. No new reload or auth flow.
- OS/local reduced-motion preferences resolve animation durations to zero.
- Clicking the QR card opens the existing camera reader directly. A synchronous
  guard prevents duplicate dialogs. USB/manual entry remains a separate option
  and a fallback inside the camera dialog. Camera status comes from the actual
  reader initialization; it is not a hardcoded connected indicator.
- Search remains 500ms; check-in, checkout, permissions and daily limits are
  unchanged. No SQLite schema or business-service changes.

## Changed code and tests

- `lib/app/app_root.dart`
- `lib/app/theme/top_gym_motion.dart`
- `lib/app/theme/top_gym_theme.dart`
- `lib/app/widgets/workspace_header.dart`
- `lib/app/widgets/workspace_sidebar.dart` (new)
- `lib/app/widgets/workspace_sliding_toggle.dart` (new)
- `lib/app/widgets/attendance_scanner_panel.dart`
- `test/workspace_motion_test.dart` (new)
- `test/shell_chrome_visual_test.dart`
- `test/app_shell_test.dart`
- `test/attendance_scanner_widget_test.dart`
- `integration_test/shell_camera_acceptance_test.dart` (new)
- Related intentional visual baselines and `pubspec.yaml` version.

## Verification evidence

Evidence root: `dist/.staging/shell-1.0.32-evidence/`.
The release manifest records final executed results, measured timings, runtime
hashes, rollback and verified SQLite backup. Hardware QR decoding is separate
from proving the camera dialog and camera initialization; no successful physical
QR scan is claimed without an actual scanned card.

## Installation and rollback

Keep `dist/TOP-GYM/TOP-GYM.exe` as the only user-facing executable.
Stage the complete runtime and verify hashes/version, launch with an isolated
database, close safely, back up the real database and prior runtime, replace only
after all gates pass, then verify the stable path with another isolated database.
If installed verification fails, use the recorded `install-state.json` rollback
path to restore the complete previous bundle while the app is closed. Do not
restore an older database over current user data for a UI-only rollback.

Production Supabase and synchronization remain untouched. Test data never
replaces the real database or outbox.

## Executed result — 2026-11-25

- Formatting passed; `flutter analyze --no-pub`: no issues (9.37s wall time).
- 10 relevant widget tests passed (43.14s); normal golden comparisons passed
  for both visual test files (35.62s). Earlier development layout failures were
  fixed before release: unbounded label height and a 2px toggle border overflow.
- 2 native Windows acceptance tests passed (102.14s including debug build).
  Captured all nine routes expanded/collapsed and responsive widths. The actual
  Windows camera reader initialized after a direct card click. Physical QR-card
  decoding and a physical USB device were not exercised; USB input/Enter,
  fallback, duplicate guarding and local attendance transactions were exercised.
- Windows Release passed (73.22s); 25 runtime files hash-verified.
- Staged and installed releases launched with separate empty SQLite databases
  and closed normally. Stable version: `1.0.32+20261125`.
- Installation: 2.33s. Full row fingerprints match across all 18 real tables;
  schema v7, 8 members, 1 staff account, 72 pending operations; integrity `ok`,
  zero foreign-key violations. No real-data mutation or migration.
- Rollback: `dist/.rollback/TOP-GYM-before-20261125-145856`.
- Backup: `%TEMP%/top-gym-alpha/backups/top_gym_alpha_pre_1.0.32_20261125-145856.sqlite`.
- Installed executable: `dist/TOP-GYM/TOP-GYM.exe`; left closed after smoke test.

Screenshots are under the evidence root's `windows/`: `route-settings-expanded`,
`route-members-expanded`, `route-attendance-expanded`, their collapsed variants,
`1920x1080-expanded`, `1366x768-expanded`, `1024-dark-large-text`,
`600-compact-dark`, `400-compact-dark`, and `camera-availability` (PNG).
The prior installed shell is retained in `before/shell-expanded.png`.
Earlier audit/edit iteration time was not continuously measured and is not
invented in the timing report.
