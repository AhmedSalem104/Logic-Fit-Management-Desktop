# Supabase synchronization and mobile owner verification

## Follow-up on 2026-11-22

- The installed 1.0.8 release remains local-only. The local database had 24
  pending outbox operations when checked read-only. A separate hosted
  development configuration is still absent, and no Supabase CLI executable
  or access token was found on PATH or in the current environment respectively.
- A read-only browser inspection found a signed-in Supabase dashboard. The
  existing project's `main` branch is labelled Production, and its overview
  reports no branches and no recorded migrations. A separate Development
  project has not yet been created. No hosted schema or data was changed.
- `SupabaseSyncService` was changed in source to stop at the earliest deferred
  or repair-required operation, and concurrent flush requests now share one run.
  The ordering and repair unit tests passed; `flutter analyze --no-pub` passed;
  the full test suite passed 80 tests with two optional tests skipped, and a
  Windows Release build succeeded. These
  local tests do not establish hosted synchronization. This source change has
  not yet been installed in the user's running application.
- Before enabling cloud use, add and verify explicit local/canonical state
  reconciliation, exercise ordering/retry and partially acknowledged backup
  restoration against separate hosted Development, verify owner RLS and phone
  access over HTTPS, and obtain the required device and owner assignments.
  A successful RPC receipt alone is not evidence of a full consistency check.
- Never send the real pending outbox to a test environment. Hosted Production
  migrations, actual member uploads and public deployment remain subject to
  explicit authorization after development verification.

## Current verified state

- Windows local authentication is independent from Supabase Authentication.
- `SupabaseBootstrap` reads only compile-time Dart defines. Without those defines the desktop application is SQLite-only, even if a local config JSON exists.
- The configuration currently available on this machine points to the project/branch marked Production. The Development build script rejects that host. No Production migration or member data upload was performed.
- The Supabase CLI is not installed/authenticated in this environment. No Development URL, publishable key, cloud staff/device assignment, or owner account is available for end-to-end hosted verification.
- The database RPC applies normalized PostgreSQL rows and the owner read model inside the receipt transaction. A local acknowledgement is returned only after the SQL transaction returns. This does not establish that a hosted Development project has the expected migrations or access setup.

## Prepare a Development desktop build

1. Create or select a separate Supabase Development project/branch. Keep the current Production project out of this flow.
2. Copy `config/supabase.development.example.json` to the ignored, untracked file `config/supabase.development.json`.
3. Fill it with the Development Project URL and its publishable key. Never put a database password, service-role key, or personal access token in this file.
4. Run `scripts/build_development.ps1 -Target windows`. The script refuses a missing/invalid environment, a secret-key format, and the known Production host.
5. In the Development project only, apply the migrations and provision an authenticated `staff_sync` user/device plus an owner account. The authenticated user UUID must have the required `gym_user_roles` and `gym_devices` assignments; local staff accounts do not create those cloud identities.
6. Start TOP GYM and use the cloud-sync action to sign in with the Development staff-sync identity. Local writes remain in SQLite and queue in the outbox while offline.

## Verify a sync from a phone

The phone experience is the Flutter Web owner portal, not the Windows desktop database. It is read-only and queries the same hosted Supabase project.

1. Build the owner web client with `scripts/build_development.ps1 -Target web` after Development has been configured.
2. Publish `build/web` to an HTTPS Development preview/site. Do not use a Production site or Production credentials for this test.
3. On Windows, sign in to TOP GYM's cloud sync with the Development sync user. Create or edit one synthetic test member. Wait for the status to show successful sync and for the pending outbox count to reach zero.
4. Open the Development HTTPS URL in the phone browser and sign in with the separate owner account. Refresh the portal and confirm the synthetic member's updated row and last successful sync time.
5. Disconnect Windows from the network, make a second synthetic change, and confirm the phone does not show it yet. Reconnect, wait for retry/sync success, refresh the phone portal, and confirm the change appears once.

Do not test with real member data until Development sync, RLS, reconciliation, and backup replay have passed. The current environment cannot complete steps 1, 5, or 2 because it lacks the separate Development project/auth provisioning and a Development HTTPS deployment. No credentials should be sent in chat; configure the ignored local file and use the authorized Supabase account flow instead.

## Verification recorded on 2026-11-22

- The installed Windows executable is `dist/TOP-GYM/TOP-GYM.exe`, version `1.0.4+20261122`. It was launched from that exact path and reached the employee login window.
- This release was built without `SUPABASE_ENVIRONMENT`, `SUPABASE_URL`, or `SUPABASE_PUBLISHABLE_KEY` Dart defines. `SupabaseBootstrap` therefore returns no client and the sync indicator correctly stays local-only. The existing local JSON config matches the project configured on the `main` branch, which is marked Production; the Development build script rejects that host.
- The Alpha SQLite database remained outside the application folder. After launch: `integrity_check=ok`, zero foreign-key violations, 1 local staff account, 2 members, 2 subscriptions, 2 payments (55,000 minor units), and 8 outbox operations still pending. There were no acknowledged operations. This is evidence that local changes are safely queued, not evidence that a phone can see them.
- `npx --yes supabase@latest test db` passed against the local stack only: 3 SQL test files and 87 pgTAP assertions. No hosted project was contacted.
- Hosted Development verification is still blocked by the absence of a separate Development project/config, authenticated CLI account, cloud staff/device provisioning, owner account, and HTTPS Development web deployment.
- A secure `npx supabase login` attempt was initiated, but this execution session cannot accept the CLI's interactive credential prompt (`NonInteractiveError`). No token was entered or stored. Supabase's official CLI login requires a personal access token, so authorization must occur privately through the user's Supabase account flow, never in chat.

Until those Development prerequisites exist, the phone will not receive changes from this Windows installation. After setup, use synthetic records and verify each change in this order: Windows shows sync complete and pending count zero; refresh the signed-in owner portal on the phone; confirm the server's last-applied time and updated row; then repeat offline, reconnect, and verify the queued change appears once. Do not use real member records or the Production URL for this test.
