# Supabase development verification

Date: 2026-11-21

## Executed locally

- `npx supabase start --exclude storage-api,imgproxy,realtime,mailpit,postgres-meta,studio,edge-runtime,logflare,vector,supavisor` — exit 0; local Postgres, Auth, Kong and PostgREST started.
- `npx supabase db reset` — exit 0; the local migration was applied.
- `npx supabase test db supabase/tests` — exit 0; 24 pgTAP assertions passed, 0 failed.
- `npx supabase db lint` — exit 0; `No schema errors found`.
- `flutter analyze` — no issues.
- `flutter test` — 15 tests passed.
- `flutter build web --release --dart-define-from-file=config/supabase.local.json` — built `build/web` successfully.
- `flutter build windows --release` — blocked before compilation because Flutter reports that Windows symlink support is disabled and requires Developer Mode.

## Scope and limits

All database commands above used the local Supabase stack. No hosted project was linked and no hosted migration, deployment, or data write was performed.

The supplied project settings URL yielded a project ref and the supplied publishable client key was validated and written only to ignored `config/supabase.local.json`. It is used as a Dart build define, not committed. The file contains no Supabase CLI access token or database password. `npx supabase projects list` therefore requires an interactive CLI login.

The database migration establishes the owner RLS boundary, core tables, and one-way sync receipt/projection. The current RPC does not yet reduce all event kinds into normalized business tables, and no production-grade conflict/reconciliation or restored-backup replay workflow has been verified. The owner read repository has no corresponding completed mobile UI. Do not treat this as a production-ready cloud replica.
