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
- [Screens and routes](#screens-and-routes)
- [Screen-led operating flows](#screen-led-operating-flows)
- [Assistant-guided workflows](#assistant-guided-workflows)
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

## Screens and routes

The following is the complete primary-screen list from the current [`AppRouteRegistry`](lib/app/navigation/app_route_registry.dart). Dialogs, editors, tabs, and detail panels are opened from their owning screen and are not separate top-level routes.

### Workspace and membership

| Screen | Route | Main purpose |
|---|---|---|
| Dashboard — لوحة التحكم | `/dashboard` | Daily operational and financial overview, indicators, and quick actions. |
| Members — المشتركون | `/members` | Search and manage member profiles, registration, member details, and related subscription actions. |
| Attendance — الحضور والانصراف | `/attendance` | Find a member, record check-in, close an open visit, and review attendance activity. |
| Active subscriptions — الاشتراكات النشطة | `/subscriptions/active` | Browse current subscriptions and open supported subscription actions. |
| Packages — الباقات | `/packages` | Maintain subscription packages and their active/archive state. |
| Membership types — أنواع العضويات | `/membership-types` | Maintain membership durations and their active/archive state. |
| Prices — الأسعار | `/prices` | Manage package/type prices and active price selection. |
| Sessions — إدارة الحصص | `/sessions` | Register sessions and manage session pricing. |
| Expenses — المصروفات | `/expenses` | Record, inspect, edit, and void supported expenses. |
| Reports — التقارير والماليات | `/reports` | Review branch-scoped operational and financial reports and their records. |

### Store and inventory

| Screen | Route | Main purpose |
|---|---|---|
| Store overview — نظرة المتجر | `/store` | Entry point for store activity and summary. |
| Products — المنتجات | `/store/products` | Manage products and inspect product details. |
| Sales and point of sale — المبيعات ونقطة البيع | `/store/sales` | Create and review store sales and receipts. |
| Purchases — المشتريات | `/store/purchases` | Register and review supplier purchases and received quantities. |
| Suppliers — الموردون | `/store/suppliers` | Manage supplier records used by purchase workflows. |
| Inventory — المخزون | `/store/inventory` | Review stock and supported inventory operations. |
| Customers and accounts — العملاء والحسابات | `/store/customers` | Manage store customer records and account information. |
| Returns — المرتجعات | `/store/returns` | Review and process supported store returns. |
| Store reports — تقارير المتجر | `/store/reports` | Review store-specific reporting. |

### Administration and training

| Screen | Route | Main purpose |
|---|---|---|
| Branches and sections — الفروع والأقسام | `/branches` | Manage branch setup, access grants, and supported section classifications. |
| Settings — الإعدادات | `/settings` | Configure application appearance, display, and supported system preferences. |
| Users and access — المستخدمون والصلاحيات | `/users-access` | Owner-controlled employee accounts, role/branch access, permissions, and audit review. |
| Exercises — التمارين | `/training/exercises` | Search and manage exercise reference records. |
| Muscles — العضلات | `/training/muscles` | Search and manage muscle reference records. |
| Nutrition foods — المواد الغذائية | `/training/foods` | Search and manage food reference records and nutrition values. |
| Workout plans — أنظمة التدريب | `/programs/workout` | Create, edit, review, change status, archive, preview, and export supported training plans. |
| Nutrition plans — الأنظمة الغذائية | `/programs/nutrition` | Create, edit, review, change status, archive, preview, and export supported nutrition plans. |

### Tabs and editor stages inside routes

These are real application views, but they open inside their owning route rather than using separate primary route paths:

- **Settings:** Appearance & identity; Club details; Language & display; General preferences; Synchronization status; AI Assistant.
- **Reports:** Members; Subscriptions & renewals; Collections; Refunds; Adjustments; Outstanding balances; Freezes; Attendance; Catalog; Audit; Sessions; Expenses. The report kind controls its applicable date meaning, filters, columns, and totals.
- **Users & access:** Employee accounts, permission review, and audit history. Account and permission administration is owner-restricted.
- **Workout editor:** Beneficiary → plan details → weekly training schedule → review and save/activate.
- **Nutrition editor:** Beneficiary → plan details and measurements → energy calculation → macro distribution → meals and foods → review/PDF preview → save/activate.
- **Store:** Store functions are separated into the nine routes above; sale, purchase, invoice, payment, return, and inventory documents open from those workspaces.

## Screen-led operating flows

The following are important in-app flows even when they are not registered as assistant walkthroughs. They use the existing screen, repository, validation, permission, and confirmation behavior.

### Dashboard and member operations

1. Choose an authorized branch from the persistent workspace context.
2. Review daily/current KPIs and alerts. Dashboard period filters apply to period analytics; current-state indicators such as live attendance remain current.
3. Use a permitted quick action or open Members, Attendance, Sessions, or the relevant financial screen.
4. Search/select the record, review its details/history, then use the available authorized action. Route visibility alone does not grant write access.

### Branches and settings

- An authorized owner creates or edits a branch, changes its active state, and can archive or restore it without deleting branch history. The owner also grants or revokes employee branch access.
- Supported section classifications can be enabled/disabled and assigned to members where applicable. A branch preference only selects a working context; it does not grant access.
- In Settings, select one of the six sections listed above, edit supported values, and choose **Save** to persist. **Cancel** restores the persisted state; restoring defaults previews the defaults until Save is selected. Assistant/sidebar preferences are local UI preferences.

### Reports

Select one of the 12 report categories, set its date range and available filters, search and page through matching records, then use PDF preview/save/print when authorized. Export uses the report query and its full matching filter, rather than only the currently visible page. Financial reports have stricter access than operational reports.

### Training and nutrition reference catalogs

From Exercises, Muscles, or Nutrition Foods, search/filter the reference list, open a record's details, and use the available create/edit/status/archive actions. The repository validates writes and linked-record rules; for example, a muscle referenced by an exercise is retained through archival rather than invalidating that exercise. Supported nutrition values are entered per serving. These reference records are local catalog data.

### Store daily operating flow

1. Select the authorized branch. Create the required categories/products and sellable SKUs in Products.
2. Add a supplier, then record a purchase with its item quantities, unit costs, any shipping, and actual manually confirmed payment. A posted purchase increases MAIN stock.
3. Transfer stock from MAIN to RETAIL when needed; transfers create equal opposite ledger entries.
4. In Sales/POS, search or scan an SKU/barcode, choose quantities and permitted discounts, and confirm the amount actually received. A walk-in sale must be paid in full; deferred/partial payment uses a named customer and due date.
5. Open the posted invoice to review immutable lines, payment history, amount due, attachment, PDF, return, and audit actions. Later collections use the existing customer-account flow.
6. Create returns against the original remaining quantities and discounted values. Select the actual settlement (refund, debt reduction, and/or named-party credit) and stock destination; damaged items enter quarantine.
7. Owner-only stock counts require the actual quantity, reason, and unchanged stock revision. Review the resulting history and Store reports.

Store payments are manually recorded as cash, transfer, or wallet; the application does not connect to a bank, card gateway, or wallet provider. Posted documents are corrected through the supported return/reversal flows rather than silently edited or deleted.

## Assistant-guided workflows

The local guided workflow registry currently contains **49 registered flows**. The tables below enumerate them all, with the main user path for each. Existing forms, validation, confirmations, and services remain authoritative; a guide does not bypass them. The live definitions and target IDs are in [`guided_workflow_engine.dart`](lib/app/navigation/guided_workflow_engine.dart).

### Members, subscriptions, and payments

| Workflow | Typical flow |
|---|---|
| Register a member | Open registration → enter identity/contact details → optionally choose the initial package, membership type, and start date → review validation → save and verify the result. |
| Edit a member profile | Select the member → edit supported profile fields → validate → save and verify. |
| Renew a subscription | Select the member → choose package and membership type → review start date and price → save renewal and verify. |
| Freeze a membership | Select the member → choose freeze start/end dates → review and confirm. |
| Unfreeze a membership | Open freeze history → choose the applicable freeze → resume through the existing action. |
| Cancel a subscription | Select the subscription → enter the supported cancellation reason → review and confirm. Cancellation does not itself create a refund. |
| Restore a canceled subscription | Select an eligible canceled subscription → review and confirm restoration. |
| Record a payment | Select member and subscription → enter amount, method, and date → validate → save and verify. |
| Refund a payment | Select member and eligible payment → enter amount and reason → validate the refundable balance → confirm and verify. |

### Attendance, sessions, and expenses

| Workflow | Typical flow |
|---|---|
| Check in | Find a member → verify the matched member → confirm check-in → verify the repository result. |
| Check out | Find the member with an open visit → select the correct visit → confirm checkout → verify closure. |
| Register a session | Open the session form → enter session and visitor details as applicable → review collected amount and visit choice → save and verify. |
| Configure a session price | Open the session price controls → review amount, active state, and default selection → save through the existing permission-checked service. |
| Register an expense | Open the form → enter description, amount, payment method, and date → validate → save and verify. |
| Edit an expense | Select the expense → update supported description or amount → validate → save and verify. |
| Void an expense | Select the expense → enter the required reason → review and confirm the void operation. |

### Packages, membership types, and prices

| Workflow | Typical flow |
|---|---|
| Create a package | Open the package form → enter the name, unique code, and optional description → validate → save and verify. |
| Edit a package | Select the package → update its name or code → validate → save and verify. |
| Activate or deactivate a package | Select the package → choose its supported status action → verify completion. |
| Archive a package | Select the package → review archive confirmation and historical-subscription impact → confirm. |
| Create a membership type | Enter its name, unique code, duration, and duration unit → validate → save and verify. |
| Edit a membership type | Select the type → update its name, code, or duration → validate → save and verify. |
| Activate or deactivate a membership type | Select the type → choose its supported status action → verify completion. |
| Archive a membership type | Select the type → review the confirmation and existing historical references → confirm. |
| Create a subscription price | Select an active package and membership type → enter the EGP amount → validate the unique active price rules → save and verify. |
| Edit a subscription price | Select the price → enter the new EGP amount → validate the active-price rules → save and verify. |
| Activate or deactivate a price | Select the price → use its supported status action → verify completion. |
| Archive a price | Select the price → review confirmation and historical references → confirm. |

### Store operations

| Workflow | Typical flow |
|---|---|
| Register a product | Open the product form → enter its required name and supported details → validate → save and verify. |
| Register a customer | Open the customer form → enter the required name and supported details → validate → save and verify. |
| Register a supplier | Open the supplier form → enter the required name and supported details → validate → save and verify. |
| Create a sale | Open point of sale → choose items and quantities → review totals and payment → confirm receipt options → save and verify. |
| Record a purchase | Open the purchase form → choose supplier and items/quantities → review totals and payment/receipt details → save and verify. |

### Workout and nutrition plans

| Workflow | Typical flow |
|---|---|
| Create a workout plan | Choose a beneficiary → enter plan details and training goal → set duration and weekly schedule → add training/rest days and exercises → review exercise parameters and order → preview → save as draft or active and verify. |
| Edit a workout plan | Select the exact plan → review beneficiary, plan details, and schedule stages → update supported exercises and parameters → validate → save and verify. |
| Change workout-plan status | Find the plan → choose an available status (draft, active, completed, or stopped) → save and verify. |
| Archive a workout plan | Find and confirm the intended plan → review archive confirmation → confirm and verify. |
| Preview/export a workout plan | Select the plan → open PDF preview → review pages and details → save or print → verify the export result. |
| Create a nutrition plan | Choose a beneficiary → enter plan details and measurements → review energy calculation and target → distribute macronutrients → build meals, add foods and portions, and order content → review/PDF preview → save as draft or active and verify. |
| Edit a nutrition plan | Select the exact plan → review beneficiary, details, energy, macros, meals/foods, and preview stages → update and validate → save and verify. |
| Change nutrition-plan status | Find the plan → choose an available status → save and verify. |
| Archive a nutrition plan | Find and confirm the intended plan → review archive confirmation → confirm and verify. |
| Preview/export a nutrition plan | Select the plan → open PDF preview → review pages and details → save or print → verify the export result. |

### Employee accounts and audit

| Workflow | Typical flow |
|---|---|
| Create an employee account | Enter display name and unique username → optionally enter phone → choose role and allowed branches/default branch → review temporary credential behavior → save and verify. Owner-only. |
| Edit an employee account | Select an account → open its editor → review identity and access → update supported values → save and verify. Owner-only. |
| Change account status | Select an account → choose the supported status action → review and confirm. Owner-only. |
| Reset an employee password | Select an eligible account → request the existing secure reset → show the generated temporary password once and require change at next sign-in. Owner-only. |
| Update permissions | Open the permissions view → select an account → review the effective permission matrix → save through the existing owner-authorized flow. |
| Review account audit | Open audit history → inspect available actor, event, branch, and timestamp details. Credential material is not shown. |

The assistant offers only flows permitted by the current account and effective permissions. A flow being listed here does not grant access. Some operations—such as refunds, account administration, archiving, printing, and exports—are restricted by their specific existing permissions and confirmation rules.

For a screen-by-screen explanation of the current UI, use the assistant's **Explain this screen** action where available. This README documents the primary route registry and registered guided workflows; it does not claim that every secondary control has a separate guide.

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
