# Logic Fit / TOP GYM Agent Workflow

These instructions apply to every future task in this repository. Work in the
existing Flutter project; never recreate it or create a user-facing release
directory for routine updates.

## Default workflow: Direct Build & Install

This is the mandatory default for code changes. It replaces the previous
mandatory staged-runtime and separate launch-environment workflow.

1. Inspect the relevant existing code and edit it in place. Keep the change
   scoped; do not recreate the project or rewrite working business logic for
   a visual change.
2. Run `dart format` on changed Dart files, then `flutter analyze --no-pub` and
   the necessary change-related checks. Apply the risk-based rules below. Fix
   failures before building or installing.
3. Build Windows Release once after completing the request, reusing the
   existing caches and approved build defines (currently
   `--dart-define=TOP_GYM_ALPHA=true`):

   ```powershell
   flutter build windows --release --no-pub --dart-define=TOP_GYM_ALPHA=true
   ```

4. Validate the output directly in `build/windows/x64/runner/Release`: expected
   version, executable, required DLLs, Flutter data bundle and SHA-256 hashes.
   Do not create a staged application bundle, duplicate runnable release,
   separate launch environment or test account for routine changes.
5. Confirm the installed application is closed before replacing any files.
   Request a normal close if it is open, allow unsaved work to be saved or
   discarded by the user, and verify the process exits. Never force-kill it,
   close an unsaved form, or overwrite running/locked application files. If it
   cannot close safely, leave installation pending and report the blocker.
6. Capture a consistent read-only SQLite/outbox baseline and retain a quick,
   hash-verified rollback copy of the existing application bundle under
   `dist/.rollback/TOP-GYM-before-<timestamp>/`. Take the verified database
   backup required for sensitive changes below before they can affect real
   data. Preserve existing backups and unrelated files.
7. Install immediately and automatically from the validated build output into
   the one permanent location, without waiting for another installation request:

   ```text
   dist/TOP-GYM/TOP-GYM.exe
   ```

   Copy the complete Flutter runtime, including `data/app.so`. Keep the same
   filename, directory and shortcuts. Do not create another user-facing release
   folder. Preserve persistent data and unrelated files in the destination.
8. Verify installed hashes against the build output and perform one brief
   startup check from the permanent path using the normal database location.
   Do not create synthetic members, financial entries or accounts in real data.
   No staged launch or separate smoke-test database is required for ordinary
   visual changes. Do not rerun lengthy UI acceptance flows for them.
9. After installation, read SQLite integrity/foreign-key results and compare
   existing business records and outbox IDs/states with the baseline. Explain
   any legitimate user operations since the snapshot separately; do not hide
   changes behind a total count alone. Never clear, acknowledge or replay the
   outbox as part of verification.
10. If checks or the build fail, do not replace the healthy installed version.
    If copying or post-install verification fails, do not approve the update:
    close normally, restore the verified runtime rollback when schema-compatible
    and verify hashes. Preserve real data. After a migration, never blindly run
    an incompatible old binary or restore an older database that loses newer
    transactions; retain backups and use a tested forward repair or an explicitly
    approved data recovery plan. Report any blocked recovery accurately.

Pure documentation changes require review of the edited instructions, not Dart
checks, a Windows build or an executable replacement. Explicit task-specific
user instructions override the automatic installation default.

## Necessary checks by risk

- Simple visual changes: format, analysis and focused checks for the affected
  component/interaction where necessary. No mandatory long UI suites, full-app
  screenshot matrix, staged runtime or separate Windows acceptance environment.
- Schema, accounting, authentication, permissions, licensing, attendance policy,
  backup/restore or outbox changes: retain specialized regression/security and
  integration checks for the affected invariants. Use the full suite when the
  change is cross-cutting or impact cannot be bounded. Do not skip security,
  financial integrity or migration verification to save time.
- Use isolated in-memory/file-backed fixtures or verified database copies for
  necessary automated tests and migration checks. These are test fixtures, not
  additional installed applications or routine parallel runtime environments.
- Back up real SQLite before deploying schema, accounting, permission or
  licensing changes that could affect it. Verify the backup and rollback
  compatibility; test versioned migrations on a copy before real application.

## Efficient iteration and timing

- If an appropriate development session is already open, use Hot Reload for UI
  iteration. Do not start a separate application environment just to make a
  simple visual edit. Use Hot Restart/rebuild only when initialization, native
  code, plugins, assets or schema changes require it.
- Reuse the existing `.dart_tool`, CMake, and Flutter build caches. Do not run
  `flutter clean`, reinstall packages, or rebuild dependencies unless a
  dependency, native toolchain, generated file, or stale-cache error requires
  that action.
- Run the final analysis and necessary checks once. Update affected goldens only
  for intentional visual changes. Do not run unrelated suites or full-app
  responsive checks after every small visual adjustment.
- Track completed checks during each task. Do not rerun a successful
  formatter, analyzer, test suite, or build when no later edit invalidates its
  result. If a later edit invalidates one, rerun only the affected check and
  the required final release gate.
- Build, install directly, and verify once after the complete request has
  passed validation. If a real build or installation defect requires correction,
  repeat only invalidated release steps; keep build caches and rollback data.
- Measure and report elapsed time for repository audit, implementation,
  formatting/analyze, necessary tests, Windows build, install and verification.
  Use a stopwatch around commands or record start/end times in the existing
  release manifest. Clearly mark unavailable historical timing; never invent
  estimates as measured results.

## SQLite and migration safety

- Preserve the real local SQLite database, local accounts, settings, audit
  history, subscriptions, payments, attendance, and every sync-outbox operation.
- The current Alpha database resolves through Dart `Directory.systemTemp` to
  `%TEMP%\top-gym-alpha\top_gym_alpha.sqlite`. Confirm the configured path
  before acting; never delete, reset, recreate, or use it as a test database.
- Use isolated database fixtures for necessary automated tests; never redirect
  normal installed operation to a test database. If a specialized test needs
  the Alpha database selector, use `TOP_GYM_ALPHA_TEST_DB=true` and a unique
  `TOP_GYM_ALPHA_TEST_DB_PATH`, never the permanent database path.
- Do not add a database migration for presentation-only changes. When a schema
  change is genuinely required, create a forward-only, versioned Drift
  migration, back up the real database first, test migration on a copy, and
  verify SQLite integrity, table counts, financial totals, and pending outbox
  counts before and after. Never use drop/recreate as a shortcut.
- Do not copy a test database into the permanent application directory.

## Cloud and release safety

- Never apply migrations to, upload data to, or otherwise modify hosted Supabase
  Production. Do not enable synchronization or clear/replay pending operations
  unless the user separately authorizes that work.
- Rollback folders are internal safety artifacts, not runnable user-facing
  releases. Do not create new staging runtimes by default. Preserve existing
  migration/test evidence, backups and the latest verified rollback; do not
  delete older artifacts without first checking for unique data or
  evidence.
- Do not publish, deploy, or create a remote repository as part of local
  development.
- Do not disrupt an active user session after verification. If the user starts
  working, preserve their session and unsaved forms; record that it was left
  open. Never force a close merely to tidy up a verification step.

## Reporting

Record each request briefly in the existing release/task evidence: change,
version, date, checks actually run, build/install status, stable path, rollback,
SQLite/outbox verification and any remaining blocker. Do not invent timings or
claim unrun tests passed. Distinguish implemented, built, installed and verified.
If the old application remains open and replacement has not happened, report
installation as pending. A successful build alone is not evidence of installation.

Workflow revision: 2026-11-25 — Direct Build & Install adopted by explicit user
request. This documentation-only update does not change the installed runtime,
SQLite, outbox, Supabase configuration or synchronization state.
