# Program workflow and index update — 1.0.50

Date: 2026-11-28

## Changes

- Replaced the Workout Plans and Nutrition Plans card index with a responsive
  table. The table keeps plan, person, summary, version, last update, status,
  and permission-checked actions; the actions remain in the last column. Row
  content opens the existing details experience. Narrow windows scroll within
  the table surface rather than the whole page.
- Added numbered workflow tabs, a step count and progress bar, and Previous / Next
  controls to the shared plan editor. Workout flow is Person & Plan → Schedule →
  Preview. Nutrition flow is Person & Plan → Calculations → Meals → Preview.
  The required person and plan name are checked before leaving the first step;
  nutrition requires an equation before moving on from calculation. Draft saving
  stays available, while activation is offered from Preview.
- Sidebar route labels and section headings are English in both Arabic and
  English app locales. Page content and titles continue to use the selected
  locale. Existing route permissions and navigation behavior are unchanged.
- No schema, SQLite, account, business-rule, outbox, or Supabase changes.

## Verification

- `dart format`: passed for changed Dart files.
- `flutter analyze --no-pub`: passed, no issues.
- `flutter test test/program_plans_test.dart --no-pub`: passed, 12 tests. This
  includes four-equation calculation behavior, plan persistence and versions,
  permission denial, editor layouts at 1366/1024/600 px, table index rendering,
  English sidebar label mapping, and Arabic/English PDF generation.
- `flutter build windows --release --no-pub --dart-define=TOP_GYM_ALPHA=true`:
  passed in 75.3 seconds. Build output:
  `build/windows/x64/runner/Release/TOP-GYM.exe`, version `1.0.50+20261128`.
- Release output contains 25 runtime files, including `flutter_windows.dll`,
  `sqlite3.dll`, `data/app.so`, and Flutter assets. Executable SHA-256:
  `0030A197FC8A65C709F71F4EEC26CCD11842FD858C0F53693CFC7BFF72E77EF3`.
  `data/app.so` SHA-256:
  `ABBB331EA622A394FAC3192BD26A004C6BEF1E5402E33150D4AC1130AD3D17DD`.
  Runtime bundle SHA-256:
  `1afd37cf0b769f9ae517b1065d0e6a667758aa3ad6a98b665b2deb9af808fa70`.

## Installation status

Installed and verified at `C:\Users\B-SMART\Desktop\Managment system desktop\top_gym_app\dist\TOP-GYM\TOP-GYM.exe` as **1.0.50+20261128**. The 25 runtime files match the validated Windows Release output; executable SHA-256 is `0030A197FC8A65C709F71F4EEC26CCD11842FD858C0F53693CFC7BFF72E77EF3`. Startup opened a Logic Fit window from the permanent path (PID 40096); the application was left open.

Rollback: `C:\Users\B-SMART\Desktop\Managment system desktop\top_gym_app\dist\.rollback\TOP-GYM-before-1.0.50-20261128-205107` (30 files, bundle SHA-256 `b3e5536c4b58036c1b7e02a916d145593f5f0176b1591f0c5a4606c9fdc8076b`). Database backup: `C:\Users\B-SMART\AppData\Local\Temp\top-gym-alpha\backups\top_gym_alpha_pre_install_1.0.50_20261128-205107.sqlite` (SHA-256 `C224310DE7B5B2AC499E8B74D40097CD7792704BA7F96FBDB4B24302849DE28B`). SQLite schema remains 18; integrity is `ok`, foreign-key violations are 0, and all 62 table fingerprints match the pre-install baseline. Members/subscriptions/payments/refunds/attendance/audit counts remain 205/259/251/3/434/4702. The 110 Outbox operations remain pending and unchanged. No sync, replay, acknowledgement, or Supabase access occurred.

The targeted program workflow tests (12), `flutter analyze`, and the Windows Release build passed. The full unrelated suite was not rerun for this install.

