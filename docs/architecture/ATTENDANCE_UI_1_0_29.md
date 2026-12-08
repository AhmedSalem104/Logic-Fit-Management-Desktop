# Attendance revision — 1.0.29+20261125

## Scope and verified causes

The attendance workspace follows the supplied `Screenshot 2026-11-25 123822.png`:
five live KPIs, a two-column scanner/manual-entry workspace, floating result
cards, a compact history toolbar, centered table headings/cells, and five-row
pagination. The current dynamic branding is retained; the reference's blue is
not hardcoded. Narrow windows stack the operational panels and keep horizontal
scrolling within the history table.

The latest user instruction sets debounce to **500 milliseconds**. Typing cancels
the timer; generation IDs discard stale query results. Enter resolves immediately.

The `00:00` defect was presentation-only: `_time()` called `cairoDate()`, which
intentionally truncates an instant to midnight. It now uses
`cairoLocalDateTime()`. A read-only inspection found six real visits, all with
non-midnight stored check-in timestamps. No stored timestamps were repaired or
rewritten. The regression verifies 10:17 UTC => 12:17 Cairo and a manual checkout
23 minutes later => 12:40, including the computed duration.

The scanner card previously opened only the camera even when the user intended
USB input. Activation now opens a focused keyboard-wedge input accepting Enter,
with a separate camera choice. Input readiness is explicitly distinguished from
physical USB connection. Camera callbacks deliver at most one result per dialog.

A second lookup defect allowed digits in an unknown prefixed QR to fall back to
a phone match. `TOPGYM:` and `LOGICFIT:` now resolve only exact opaque tokens or
member UUIDs, within the current branch and excluding archived members. Manual
names, phones, membership codes and bare tokens retain their existing search.

## Preserved rules

Actual registration/checkout continues through the existing repository
transactions and authorization: one visit per Cairo calendar day; manual
checkout or closure at the stored 60-minute deadline; authorized predefined
override reasons. QR recognition alone never grants access or creates a visit.
UI submission guards and repository uniqueness prevent duplicate writes.
No schema migration, business calculation, production Supabase configuration,
sync activation, outbox replay or deletion is included.

## Verification

- `dart format`: changed Dart files formatted.
- `flutter analyze --no-pub`: no issues (final analyzer 4.6s reported).
- Full Flutter suite: **136 passed, 3 optional skips**; 73.47s wall time.
- Native Windows integration: **1 passed**, encompassing login/branch entry,
  search, dedicated USB input and Enter, unknown QR rejection, camera opening,
  attendance/checkout, duplicate prevention, real timestamps, responsive views
  and themes. Native build 40.4s; complete command 73.26s.
- Exact 499/500ms boundary tested using Flutter's fake clock; native rendering
  uses wall time so the boundary assertion is intentionally widget-only.
- Windows Release: successful, 68.7s reported / 70.28s command wall time.
- Staging: 25 runtime files hash-verified, version 1.0.29+20261125; startup and
  normal close verified against an isolated empty SQLite database.

Evidence: `dist/.staging/attendance-1.0.29-evidence/` contains logs and widget/native
captures at 1366, 1024 and 600 widths. Native Windows initially follows the OS dark
theme; `windows/acceptance-dark-1366.png` and `acceptance-light-1366.png` explicitly
label the actual rendered themes (the original test filenames assumed light).

The HP HD Camera is enumerated and the native reader initialized with an active
preview. Decoding a physical QR in front of that camera and a physical USB reader
remain unverified. Automated keyboard-wedge and fallback flows passed. No claim
of physical scanner connection is made.

## Changed files and release protection

- `lib/app/app_root.dart`: layout, search, scanner flow, times, pagination, guards.
- `lib/app/widgets/attendance_scanner_panel.dart`: scanner panel/input dialog.
- `lib/data/repositories/gym_repository.dart`: exact prefixed QR lookup.
- `test/attendance_scanner_widget_test.dart`, `test/local_repository_test.dart`:
  UI/clock/search/scanner/repository regression coverage and visual baselines.
- `integration_test/attendance_revision_test.dart`: native Windows acceptance.
- `test/goldens/attendance-*.png`, `pubspec.yaml`, this report.

This release also includes the previously validated, not-yet-installed 1.0.28
member-management work documented in `MEMBER_CORRECTIONS.md`.
Its cloud correction-operation support remains pending Development validation.

Installation status, real database backup, runtime hashes and the preceding
bundle's rollback location are recorded in the permanent release manifest only
after the installed-path startup verification succeeds. Never infer installation
from this build report alone. No user-facing release directory is created.
