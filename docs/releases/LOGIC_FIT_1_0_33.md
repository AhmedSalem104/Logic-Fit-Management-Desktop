# Logic Fit 1.0.33 — English localization and compact settings

## Delivered source changes

- Central Arabic/English ARB catalogs: 1,048 application messages, generated
  Flutter localization delegates, and a compatibility adapter for existing
  domain feedback and report labels.
- Localized dashboard, members, attendance/scanning, packages, prices,
  membership types, ten reports, branches/sections, settings, authentication,
  owner-portal presentation, shared navigation, menus, forms and notifications.
- RTL Arabic and LTR English follow the saved locale. Existing open forms and
  displayed validation errors follow immediate language changes. Original
  member, staff, branch, package and duration names remain original data.
- Fixed a reproduced settings regression: saving an older mounted Settings
  form could replace a language saved from the header. Settings now uses the
  live provider; Cancel reloads the last committed settings.
- PDF labels and direction use the captured document locale. Arabic user data
  remains correctly shaped in English output. The QR print layout now keeps
  the QR, identifier and footer within the A6 page with a long club name.
- Settings appearance controls and live preview use responsive columns and
  compact section tabs, preserving the shared header/sidebar.
- Reports custom period picker is centered and constrained to 560 x 620 logical
  pixels, shrinking safely with the available window instead of filling it.

No schema migration, business policy, financial calculation, phone uniqueness,
account permission, cloud environment or synchronization behavior was changed.
Report read queries retain their calculations and provide raw cell metadata so
formatting does not translate stored user values.

## Executed checks

Evidence: `dist/.staging/settings-1.0.33-evidence/`.

- Formatting: PASS for changed Dart sources and tests.
- Final `flutter analyze --no-pub`: PASS, no issues.
- Final full `flutter test --no-pub`: **149 passed, 3 optional skips**.
  Optional skips require an explicit v3 migration copy, v6 branch migration
  copy, or local Supabase credentials; none was enabled or claimed as verified.
- Settings/localization focused regression: 13 passed before final full suite.
- Native Windows shared-shell/settings acceptance: passed, all nine routes,
  expanded/collapsed, light/dark, large text and compact widths.
- Final native English acceptance: passed, nine routes at
  1920/1366/1024/600, member detail tabs and action dialogs, registration
  validation, open-dialog locale changes, saved header language and sync status.
- File-backed restart test: saved English preference, original accounts,
  member data and outbox retained.
- PDF tests: QR, subscription, receipt and ten English report types generated.
  PDF pages were rendered and inspected, including the QR and Arabic original
  values in an English document. Physical printer output was not exercised.

Initial acceptance assertions used two incorrect label literals (missing the
required marker, and a different name-required message). They were corrected
against the actual form labels; final widget and native runs passed. The
original failing logs remain in the evidence folder.

## Evidence and maintained files

- `changed-files.txt` lists source/test/generator files touched in this update.
  Root configuration changes: `pubspec.yaml`, `l10n.yaml`,
  `analysis_options.yaml` (excludes historical dist/tmp source snapshots only).
- `full-tests-final.txt`, `analyze-final.txt`,
  `windows-l10n-verified.txt`, `windows-acceptance.txt`.
- `windows/`: Arabic Settings, compact report date picker, and shared shell.
- `windows-l10n/`: English routes and member dialogs.
- `pdf/`: generated English documents and visual renders.
- `docs/architecture/LOCALIZATION.md`: adding messages, data boundaries,
  formatting, PDF behavior and regression commands.

## Release gate and rollback

The final release manifest is authoritative for installed verification. Build
the cached Windows Release with `TOP_GYM_ALPHA=true`, stage the complete bundle,
verify version and hashes, and smoke-test with isolated SQLite. Only then back
up the real database and previous complete runtime, install at
`dist/TOP-GYM/TOP-GYM.exe`, verify hashes and launch that exact path with an
isolated English-language database. Close the verified app normally.

For rollback, close the app normally and restore the recorded previous runtime
bundle. Do not restore an older database over current business data for this
presentation-only change. `stage-install.ps1 -Mode Rollback` verifies hashes and
restores the recorded runtime.

## Verification limits

- Windows file/printer dialogs follow the operating system or driver language.
- Original names and other user-entered data intentionally retain their language.
- No hosted Supabase connection, synchronization or production mutation was
  performed. Pending operations must remain unchanged during installation.
- Test/build timings are measured in `*-seconds.txt`. Earlier audit and editing
  time was not separately instrumented and is not presented as a measurement.

## Installed result — 25 November 2026

Installed and launch-verified **1.0.33+20261125** at the permanent
`dist/TOP-GYM/TOP-GYM.exe` path. All 25 staged runtime files match their
SHA-256 hashes. The installed executable displayed the saved-English staff
sign-in screen using a synthetic, isolated SQLite fixture and closed normally.
The real database was not used for smoke tests.

The real database and verified backup match across all 18 tables: schema 7,
8 members, 1 local staff account and **78 pending outbox operations**. Integrity
is `ok`, with zero foreign-key violations. These are the counts observed before
and after this installation, not copied from the previous release's report.

Rollback runtime:
`dist/.rollback/TOP-GYM-before-20261125-160723/`.
Verified database backup:
`%TEMP%/top-gym-alpha/backups/top_gym_alpha_pre_1.0.33_20261125-160723.sqlite`.

Final measured wall times: analysis 8.12s; full tests 116.48s; final native
English acceptance (including cached debug build) 89.87s; Windows Release
76.79s; staging/hash validation 1.01s; backup/rollback/install 2.93s.
Earlier iteration/test logs are retained separately. The app is left closed.
