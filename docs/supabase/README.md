# Supabase integration status

This document describes the checked-in development integration. Local Supabase migration, canonical-sync, owner-read and RLS tests have been run against the local Docker stack only. The hosted branch is marked Production; no hosted migration, member upload, deployment or production sync validation has been performed.

Do not use a hosted URL from an ignored local config file as a development target. For a future development deployment, obtain a separate development project URL and publishable key through the approved account workflow. Client configuration is supplied at build time with `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY`; no secret key belongs in the Flutter client.

## Access model

- Windows staff continue to authenticate against local SQLite and can work offline.
- Sync requires an authenticated Supabase user with an enabled `staff_sync` role and assigned device. The server binds actor and organization scope to the authenticated identity and assigned device.
- Owner accounts sign in with Supabase Auth. RLS limits organization and read-model rows to organizations where the authenticated user has an enabled owner role. Anonymous access and direct owner writes are denied.
- Owner self-service signup is disabled. A project administrator provisions owner, staff-sync user, organization and device outside the client.
- The Flutter Web owner portal is a read-only view for the dashboard, members and attendance. It offers no mutation controls and fails closed when Supabase configuration is absent.
- Service-role keys, database passwords and Supabase personal access tokens are never stored in tracked source files or supplied through chat.

## Canonical sync

The ordered outbox sends stable operation IDs, per-device sequence numbers, payload versions and hashes to `apply_sync_operation`. The RPC validates the authenticated principal, enabled device/role, operation order, idempotency and supported business rules, then updates the normalized canonical tables, owner projection, audit state, device sequence and receipt in one database transaction. A receipt is created only after the canonical operation succeeds.

Local verification covers catalog-backed member, subscription snapshot and payment writes; member update order; duplicate replay; retry after a simulated network outage; canonical/local price, date and amount comparison; owner-scoped reads; and denied direct owner writes. Local SQLite remains the write source while offline.

## Local verification evidence

- Local pgTAP/RLS suite: 3 SQL files and 87 assertions passed.
- Authenticated Flutter-to-local-Supabase integration: passed for canonical writes, operation ordering, replay idempotency, retry and local/canonical readback.
- Owner portal widget tests: sign-in, organization-scoped read-only navigation, member and attendance views, sign-out clearing and no mutation controls passed.
- Web release compilation: passed. Without explicit build-time configuration the portal displays a safe unconfigured state.

These results verify local development code and the local Supabase stack. They do not establish hosted-account readiness or production readiness.

## Remaining external and unverified work

- A separate hosted development project, configured with a development URL and publishable key.
- Administrator-controlled provisioning of the owner role, sync user and device in that development project.
- Browser CORS and authenticated sign-in verification against the hosted development environment.
- A pre-sync SQLite snapshot containing pending outbox events was restored and replayed successfully against local PostgreSQL. Restore after a partially acknowledged historical backup has not been tested against hosted development.
- CLI account authentication and development-project migration credentials are not available here. No production credentials were requested or used.
- Production migration application, real-member upload and public deployment require explicit authorization and are intentionally unperformed.
