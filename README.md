# TOP GYM

Offline-first gym management application for one Windows PC. Flutter Web owner access is planned as a later, read-only client. This repository follows the parent `TOP_GYM_PROJECT_SPEC.md`; the design archive is a visual reference, not application code.

## Local setup

The project targets Flutter 3.44.8 / Dart 3.12.2. Then run:

```powershell
flutter pub get
dart run build_runner build
dart format lib test
flutter analyze
flutter test
```

## Training media credits

The in-app training library stores the source and license with each imported
image. RepDB images are used inside Logic Fit under its commercial in-app free
tier, with the required visible credit: [Exercise data by RepDB
(repdb.co)](https://repdb.co). See
[`docs/training-library-assets.md`](docs/training-library-assets.md) for the
full asset sources, curation rules, coverage report, and attribution details.

Drift code is generated from `lib/data/local/tables.dart` and `app_database.dart`. Schema version 1 creates the local tables; future schema changes must add explicit, data-preserving migrations. SQLite files are created by `drift_flutter` under the platform app-data directory.

Build targets are Windows and Web. Windows native builds require Visual Studio C++ tools and Windows SDK; Flutter may require Windows Developer Mode to create plugin symlinks.

## Supabase development

The Flutter client reads `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` from Dart build defines. A project-specific local file at `config/supabase.local.json` is ignored by Git; build with `flutter run --dart-define-from-file=config/supabase.local.json`. Without both values the app stays offline and Supabase is not initialized. The publishable key is client-side configuration; never put a database password, personal access token, or service-role/secret key in Flutter configuration.

The CLI is pinned as a local development dependency (`npx supabase`). SQL migrations and pgTAP security checks are in `supabase/`. Run `npx supabase start`, then `npx supabase test db supabase/tests` for local checks. Applying a remote migration requires an authenticated Supabase CLI session and database credentials; no remote migration is run by build or test commands.

Cloud sync is a one-way, authenticated outbox foundation. It requires a server-provisioned `staff_sync` user and device, while owner access is RLS read-only. The local SQLite repository remains the offline source of truth.

See `docs/architecture/ARCHITECTURE.md` for the current architecture and audit, `docs/architecture/ADDING_NEW_FEATURE.md` for the feature workflow, `docs/architecture/README.md` for retained domain decisions, and `docs/business-rules/spec-alignment.md` for business rules. Cairo is bundled at `assets/fonts/Cairo-Variable.ttf`. The permanent installed executable is not replaced by development builds.
