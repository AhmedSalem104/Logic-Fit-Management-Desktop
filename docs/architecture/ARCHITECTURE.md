# TOP GYM Architecture

## Scope and audit

TOP GYM is an existing local-first Flutter desktop application. This work extends its architecture in place; it does not recreate the app, reset SQLite, change business rules, enable synchronization, or touch the permanent executable. The Windows app uses Flutter, Riverpod, Drift/SQLite, repository-owned transactions, local staff authentication, and a Supabase client that is only configured for an explicitly supplied Development build configuration.

The codebase already had useful boundaries in `lib/domain`, `lib/data/local`, `lib/data/repositories`, `lib/cloud`, and `lib/app`. It was not consistently feature-first: several production screens and workflows are still large files directly under `lib/app`, and the settings UI used to be a dialog. Some presentation code also queried Drift directly. Rewriting the mature member and finance modules all at once would raise migration risk without improving data safety.

The incremental changes in this phase add `lib/features/settings/{domain,data,presentation}`, a centralized route registry, semantic theme construction, a shared display formatter, and repository access for attendance override options. The remaining large screen files and the current broad `GymRepository` are known refactoring targets, not silently considered complete.

## Current project boundaries

```text
lib/
  app/                 composition, startup, Riverpod providers, shell and existing screens
  cloud/               Development-only Supabase bootstrap, sync, owner access
  data/local/          Drift schema, generated code, migrations and local SQLite setup
  data/repositories/   transactional domain operations and query models
  design_system/       shared theme tokens and display formatting
  domain/              calendar, money, phone and other deterministic rules
  features/branches/  branch bootstrap, branch authorization and repository
  features/settings/   typed local settings model, repository and settings screen
  features/training_catalog/ exercise, muscle and nutrition-food CRUD plus one-time tenant import
  security/            local authentication and staff-role definitions
```

`app_root.dart` remains a large integration surface. It is a composition root today, not a pattern to copy for new features. Existing screens should move incrementally after extracting independently testable state and repository operations.

## Dependency direction

```mermaid
flowchart TD
  UI[Presentation widgets] --> APP[Riverpod application state]
  APP --> DOMAIN[Domain rules and typed models]
  APP --> REPO[Repositories]
  REPO --> DOMAIN
  REPO --> SQLITE[Drift / SQLite]
  REPO --> AUDIT[Audit + transactional outbox]
  SYNC[Sync worker] --> SQLITE
  SYNC --> CLOUD[Authenticated Supabase Development API]
```

Widgets may call providers and application services. They should not create SQL statements or write Drift tables. Repositories own authorization checks, validation, database transactions, audit records, and transactional outbox creation for business mutations. Domain rules should not import Flutter or Drift. Cloud transport consumes the outbox and must not become the source of truth for a local action before local commit.

Settings are an intentional local-only exception to the business outbox: device preferences are stored atomically in SQLite and locally audited, but not synchronized. Club identity fields are currently stored in the local settings record; propagating those fields to documents or multiple devices requires an explicit shared-club settings design and authorization review.

## Startup and state flow

`ProviderScope` creates the Drift database and repositories. Database initialization runs migrations, idempotently bootstraps the `MAIN` branch and its optional section classifications, and seeds catalog defaults before loading typed settings and local attendance recovery. The authenticated session is separate from navigation state. The application shell maps `AppRouteId` metadata into existing shell selections; it currently uses an `IndexedStack` so changing a primary view does not recreate the authentication session. At login, `WorkspaceLandingResolver` honors the configured start page only when the user may view it; otherwise it selects the first visible route in sidebar order. If a permission is revoked during the session, the shell moves to the first remaining accessible route instead of forcing the user onto a hidden Dashboard.

The settings notifier keeps the persisted value plus a preview value. Preview updates theme and display formatting in memory; Save persists through `SystemSettingsRepository`; Cancel restores the initial value; Reset previews approved defaults and is persisted only by Save. A provider refresh after process restart reloads settings from SQLite.

## Local persistence and transactions

Drift `schemaVersion` is **15**. Migrations are forward-only. The branch/section migration adds employee branch assignments and branch ownership to scoped history; existing records use the approved `MAIN` branch and existing members remain unclassified. Later migrations add QR, session, permission, expense, and local training/nutrition catalog support. The v15 migration adds exercise, muscle, food, and one-time import mapping tables; it does not rewrite existing member, subscription, payment, refund, attendance, audit, settings, or outbox rows. Sensitive migrations are validated on disposable file copies before a live database upgrade.

The expense ledger and its accounting/reporting rules are documented in [EXPENSES.md](EXPENSES.md).

The existing `app_settings` key/value table is used with namespaced `system_settings.*` keys, a settings model version, and `branch.active.<local-user-id>` for each employee's preferred active branch. Branch preference changes are validated against that employee's accessible active branches before persistence. This local workspace preference is not a permission grant and is not synchronized.

Business records remain in their existing relational tables. A successful business operation should write its primary records, audit row, and outbox operation in one SQLite transaction. Money remains integer piasters; business dates remain Cairo date-only values, while event times are UTC instants. This change does not rewrite subscription, payment, refund, freeze, or attendance calculations.

Training and nutrition reference records use `TrainingCatalogRepository`. Mutations enforce an enabled actor's permissions and write an audit event atomically with the local record. These catalogs remain device-local because canonical Supabase operations are not available. The owner-only tenant importer verifies the archive hash and branch scope, maps memberships to the local `MAIN` branch, assigns fresh unique member codes and QR tokens, and records stable source mappings for idempotency. It preserves legacy blank/invalid phones and refuses phone collisions. It creates no outbox operations and does not connect to Supabase. Its financial import uses one amount-paid summary per subscription; raw transaction details are excluded because 13 source summary mismatches prevent safe event-by-event reconstruction.

## Authentication, authorization, and route registry

`AppRouteRegistry` is the metadata source for primary destinations: stable route ID, Arabic display label, icon, identity color, and minimum staff role. The registry drives shell selection, sidebar entries, and view-level route denial. It is not the complete per-operation authorization system. Sensitive writes must continue to validate the actor and permission in the repository/service independently of whether the UI item is visible.

Local staff authorization uses the existing owner/manager/staff role model plus an independent branch-grant dimension. Owner can access every non-archived branch; Manager and Staff require an explicit assignment. Existing local employees receive `MAIN` access without widening their roles. Disabled accounts are denied, and writes to inactive branches are rejected. The authenticated shell loads this employee's active branch context, displays an authorized branch switcher, and the operational repository scopes member, attendance, dashboard, and report reads to that context. Member/profile, subscription, financial, freeze, and attendance writes validate both the authenticated actor and the selected branch at the repository boundary. The Settings module provides local branch CRUD, staff grants, and optional section management; member registration, section assignment, and the Members filters use the current branch's optional classifications. A fully granular role-permission matrix is still future work and must be enforced at the domain boundary.

Branch create/edit/activate/deactivate/archive/restore, employee grant/revoke, section enable/disable, and member section-classification operations are transactionally audited. Branch records are archived rather than hard-deleted. Existing sections are not cleared when disabled. Branch administration currently remains local-only: these operations intentionally do not create unsupported outbox messages, and no cloud synchronization is enabled until matching canonical Supabase operations and server validation are available. Ordinary member/domain outbox events carry the resolved `branch_id`; existing pending outbox payloads are unchanged.

## Design system

`lib/app/theme/top_gym_theme.dart` centralizes semantic colors, spacing, radii, theme presets, contrast-aware text-on-brand colors, and common Material component shapes/states. `buildTopGymTheme` creates Light/Dark themes from settings. Cairo is bundled at `assets/fonts/Cairo-Variable.ttf` and configured in `pubspec.yaml`. Date/time formatting is centralized in `TopGymDisplayFormat`, while date calculation stays in the domain `BusinessClock` for Africa/Cairo.

The theme is not yet a complete token migration: older feature widgets still contain some purpose-specific chart, status, and legacy colors. New components must use semantic theme colors. Existing special-purpose palettes should be migrated feature-by-feature with visual and widget tests rather than bulk replacing colors that encode different business states.

## Synchronization boundary

The desktop remains SQLite-first. `SupabaseBootstrap` only accepts a Development environment with a valid HTTPS Supabase URL and publishable key. It does not infer a live connection from configuration. Pending, repair-required, and acknowledged operation counts are local diagnostics. An acknowledgement timestamp proves receipt only; it does **not** prove that canonical PostgreSQL projections match SQLite. The branch migration does not rewrite outbox payloads, replay operations, contact Supabase, or change host configuration. Hosted Production is not configured or modified by this phase, and synchronization is not enabled from Settings.

## Known risks and measured scope

- The largest files remain `members_screen.dart`, `app_root.dart`, and `gym_repository.dart`; they are candidates for incremental extraction with regression tests.
- Some list workflows currently load broad sets before filtering/paging. This phase does not claim a measured database performance improvement or change query results. Dashboard paths already use aggregate repository queries.
- App shell and several screens still use the legacy presentation layout. The central theme now governs new settings and common Material defaults, but every custom component still needs visual audit.
- There is no durable last-sync error field in local settings/outbox diagnostics, so Settings cannot display an error string that the system does not persist.
- Club phone/address are stored but not yet consumed by a report or print template. They are exposed as local profile preferences only.
- English localization is not offered because the application does not yet have a complete English localization catalog.

## Validation and rollback

Run `dart format` on changed Dart files, `flutter analyze`, the full `flutter test` suite, the file-backed v6-to-v7 migration test, and a Windows Release build. Keep a verified pre-migration SQLite backup for any later live upgrade; roll back with that backup and the prior application bundle rather than a destructive reverse migration. Preserve the existing database, accounts, history, outbox rows, and installed release. See `BRANCHES_PHASE_B_IMPLEMENTATION.md` for the snapshot, tests, and current live-upgrade gate.
