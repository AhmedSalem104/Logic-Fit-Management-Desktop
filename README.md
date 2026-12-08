# Logic Fit Management Desktop

<p align="center">
  <img src="assets/branding/logic_fit_app_icon.png" width="88" alt="Logic Fit logo">
</p>

<p align="center">
  <strong>Offline-first gym management for everyday operations.</strong><br>
  إدارة متكاملة للنادي الرياضي، تعمل محليًا وتدعم العربية والإنجليزية.
</p>

<p align="center">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.44.8-02569B?logo=flutter&logoColor=white">
  <img alt="Dart" src="https://img.shields.io/badge/Dart-3.12.2-0175C2?logo=dart&logoColor=white">
  <img alt="Platform" src="https://img.shields.io/badge/Platform-Windows-0078D4?logo=windows&logoColor=white">
  <img alt="Version" src="https://img.shields.io/badge/Version-1.0.73%2B20261207-5B7CFA">
</p>

**Logic Fit** is a Windows-first desktop application for managing gym members, memberships, attendance, finances, training and nutrition programs, inventory, and day-to-day club operations. It is built with Flutter and keeps local business data in SQLite so core workflows do not depend on an internet connection.

> **بالعربية:** Logic Fit هو نظام مكتبي لإدارة النادي الرياضي. يدعم تسجيل الأعضاء والاشتراكات والحضور والعمليات المالية، إلى جانب برامج التدريب والتغذية وإدارة المتجر والمخزون. يعمل محليًا على Windows مع دعم الواجهتين العربية RTL والإنجليزية LTR.

| | |
|---|---|
| **Current source version** | `1.0.73+20261207` |
| **Primary target** | Windows desktop |
| **Application data** | Local SQLite database, managed through Drift |
| **Languages** | Arabic and English |
| **Cloud services** | Optional Development-only Supabase configuration; disabled in a normal local build |

## Contents

- [What it includes](#what-it-includes)
- [Architecture and data safety](#architecture-and-data-safety)
- [Technology](#technology)
- [Get started](#get-started)
- [Run, test, and build](#run-test-and-build)
- [Optional Supabase Development setup](#optional-supabase-development-setup)
- [Project structure](#project-structure)
- [Project documentation](#project-documentation)
- [Training media credits](#training-media-credits)
- [License](#license)

## What it includes

- **Daily operations:** dashboard, member records and profiles, attendance and checkout, subscriptions, renewals, sessions, packages, membership types, and pricing.
- **Finance:** collections, payment records, expenses, refunds, balances, receipts, and financial reporting, using the application's existing business rules.
- **Training and nutrition:** workout and nutrition plans, exercise and muscle references, food records, and related plan workflows.
- **Store and inventory:** products, sales, purchases, suppliers, stock, customers, returns, and store reports.
- **Administration:** branches, employee accounts, role-based access, settings, and audit history.
- **Navigation and assistance:** grouped navigation, command search, favorites, quick actions, local system help, and supported guided workflows.
- **Desktop experience:** Arabic RTL and English LTR, light and dark themes, responsive dialogs, and the Cairo font bundled with the app.

The exact operations available to a user depend on their account role, effective permissions, branch access, and the application's current configuration.

## Architecture and data safety

Logic Fit is **local-first**. The Windows application uses SQLite as its local source of truth. Flutter widgets use application state and repositories; repositories own business validation, authorization checks, transactions, and audit behavior. Supported synchronized business writes use the existing transactional outbox contract.

- SQLite is initialized and migrated through Drift. Schema changes are forward migrations; they must preserve existing user data.
- Business operations must go through the existing services and repositories. Do not write directly to tables from UI code or bypass permission checks.
- Money is stored in integer minor units (piasters); business-date rules use the Cairo timezone.
- Local authentication and application permissions protect normal application workflows. They are not a substitute for operating-system protection of the device and database file.
- Supabase is **not initialized in the standard offline build**. The optional Development bootstrap requires explicit local configuration and server-side provisioning. A configured client or an acknowledged outbox operation alone does not establish production sync readiness.
- Do not commit local Supabase configuration, credentials, SQLite databases, backups, or pending outbox data.

Read [the architecture guide](docs/architecture/ARCHITECTURE.md) before changing storage, permissions, synchronization, or database migrations.

## Technology

| Area | Implementation |
|---|---|
| UI and desktop shell | Flutter / Dart |
| Application state | Riverpod |
| Local database | SQLite through Drift |
| Domain rules | Dart modules for money, dates, phone normalization, and business operations |
| Authentication and access | Local staff accounts, roles, effective permissions, and branch grants |
| Documents and media | PDF/printing, file selection, camera/scanner integrations |
| Optional cloud boundary | Supabase Flutter client, Development configuration only |

## Get started

### Prerequisites

- Windows with the **Desktop development with C++** workload and Windows SDK installed through Visual Studio.
- Flutter **3.44.8** with Dart **3.12.2** (the versions used by this project).
- Git and an internet connection for downloading Flutter packages.

Check your toolchain:

```powershell
flutter doctor -v
flutter --version
dart --version
```

### Clone and prepare

```powershell
git clone https://github.com/AhmedSalem104/Logic-Fit-Management-Desktop.git
cd Logic-Fit-Management-Desktop
flutter pub get
```

Generated Drift code is checked into the repository. If you change a Drift table or generated source, regenerate code with:

```powershell
dart run build_runner build
```

Start the standard local/offline desktop app:

```powershell
flutter run -d windows
```

No Supabase credentials are required for ordinary local development.

## Run, test, and build

```powershell
# Static analysis
flutter analyze

# Unit and widget tests
flutter test

# Format Dart source and tests
dart format lib test

# Build the Windows desktop application
flutter build windows --release
```

Windows builds require the Visual Studio C++ toolchain. On some Windows installations, Flutter also requires Developer Mode to create plugin symlinks.

For a release installation, database migration, backup, and rollback, follow the project procedures in [AGENTS.md](AGENTS.md) and the relevant release report. A normal development build should not be installed over a user's existing release database.

## Optional Supabase Development setup

The local application remains usable without cloud configuration. To build against a **separate Development Supabase project**:

1. Copy `config/supabase.development.example.json` to `config/supabase.development.json`.
2. Set `SUPABASE_ENVIRONMENT` to `development`, and provide the Development project's HTTPS URL and **publishable** key.
3. Build using the guard script:

   ```powershell
   .\scripts\build_development.ps1 -Target windows
   ```

The script rejects a missing configuration, a secret/service-role key, and the known Production host. The local `config/supabase.development.json` is ignored by Git. Never place database passwords, service-role keys, personal access tokens, or other secrets in Flutter defines or source files.

The Supabase CLI is a local development dependency. To run the SQL tests against a local Supabase stack:

```powershell
npx supabase start
npx supabase test db supabase/tests
```

This starts and tests the local stack; it does not apply migrations to a hosted project. Hosted Development sync additionally requires the project migrations and authorized staff/device provisioning. See [sync and owner-client verification](docs/operations/SYNC_AND_MOBILE_VERIFICATION.md). Production hosting and real-user data must not be used as a test environment.

## Project structure

```text
lib/
├── app/                 App startup, shell, navigation, and integrated screens
├── cloud/               Optional Development bootstrap and sync boundary
├── data/
│   ├── local/           Drift schema, generated code, and migrations
│   └── repositories/    Queries and transactional business operations
├── design_system/       Shared themes, tokens, and display formatters
├── domain/              Deterministic business rules and value logic
├── features/            Branches, expenses, plans, reports, sessions,
│                        settings, store, training catalog, and user access
├── l10n/                Arabic and English localization resources
└── security/            Local authentication and permission definitions

assets/                  Branding, font, and bundled images
docs/                    Architecture, business rules, operations, releases
scripts/                 Development build and verification utilities
supabase/                Development SQL migrations and database tests
test/                    Unit and widget tests
integration_test/        Desktop acceptance and integration tests
```

For the approved workflow for adding a feature, including route registration, permissions, repository boundaries, and tests, see [Adding a feature](docs/architecture/ADDING_NEW_FEATURE.md).

## Project documentation

- [Architecture and data boundaries](docs/architecture/ARCHITECTURE.md)
- [Adding a feature](docs/architecture/ADDING_NEW_FEATURE.md)
- [Business rules](docs/business-rules/spec-alignment.md)
- [Training and nutrition library](docs/training-library-assets.md)
- [Users, roles, and administration](docs/architecture/USERS_ROLES_ADMIN.md)
- [Supabase Development and owner-client verification](docs/operations/SYNC_AND_MOBILE_VERIFICATION.md)
- [Release notes](docs/reports/logic-fit-release-1.0.73-20261207.md)

## Training media credits

Exercise illustrations from RepDB are used inside Logic Fit under its commercial in-app free tier, with the required visible attribution: [Exercise data by RepDB](https://repdb.co). Other media sources and their license/attribution requirements are recorded with the assets and documented in the [training library attribution guide](docs/training-library-assets.md). Do not extract or redistribute bundled media as a separate dataset.

## License

There is currently no `LICENSE` file in this repository. Until a license is added, do not assume that source code, branding, or bundled media may be reused or redistributed. Media may have separate source-specific terms documented above.
