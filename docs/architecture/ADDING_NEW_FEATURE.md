# Adding a Feature to TOP GYM

This guide adds a primary screen without bypassing authentication, local transactions, or the shared design system. Use a small vertical slice first; move existing modules incrementally rather than relocating all screens at once.

## 1. Create a feature boundary

```text
lib/features/example/
  domain/       typed value models and business rules (no Flutter or Drift)
  data/         repository implementation / serialization if feature-specific
  application/  Riverpod providers or commands (add when state needs orchestration)
  presentation/ screen, dialogs and feature-only widgets
```

Do not create empty layers. A small read-only feature may only need a presentation screen and an existing repository query. Add a domain service when it owns a reusable business rule; add a repository when it owns persistence or a transaction.

## 2. Define operation and authorization first

Before making a button, specify the operation's inputs, validation, allowed actor roles, database effects, audit event, outbox operation, and failure behavior. Put permission checks inside the service/repository operation. UI visibility is an additional usability filter, never the security boundary. For local data changes, primary rows, audit records, and outbox rows must commit or roll back together.

Keep query models typed. Presentation code should not issue Drift selects or construct SQL. Extend a repository method and test it against an in-memory or temporary database.

## 3. Register a primary destination

Add an `AppRouteId` and a single `AppRouteMetadata` entry in `lib/app/navigation/app_route_registry.dart` with its stable ID, Arabic label, icon, identity color, and minimum route role. Ensure the registry ID remains unique. Then:

1. Add the screen to the shell's screen enum/indexed content.
2. Resolve the registry entry from shell navigation rather than duplicating its label/icon.
3. Gate entry using the authenticated session role.
4. Add a test that the route metadata exists and unauthorized roles cannot select it.
5. Add an operation-level test for each protected write; route denial alone is insufficient.

Secondary dialogs and workflows do not become primary routes unless product scope explicitly approves a new primary screen.

## 4. Use shared design tokens

Read colors, spacing, radii and component defaults from `lib/app/theme/top_gym_theme.dart` and `Theme.of(context).colorScheme` / `textTheme`. Use Cairo (already bundled and declared) and `Directionality` inherited from the Arabic app shell. Avoid introducing page identity colors into controls, borders, tables, or status indicators. Use existing responsive helpers where available and test both dark and light theme.

## 5. Add state and connect data

Use Riverpod providers in `lib/app/providers.dart` or feature-local providers when the state is only used by that feature. Keep widget-local state for ephemeral dialog state. Keep navigation/session state above feature screens so switching views does not recreate authentication. Do not cache repository data unless invalidation and refresh rules are explicit.

For a database mutation, await the repository commit before showing success or closing a dialog. Invalidate only the providers whose query results changed. Preserve form input on errors and guard against duplicate submission.

## 6. Settings example

The System Settings feature is a working example:

- `features/settings/domain/system_settings.dart` is the typed, validated local settings value.
- `features/settings/data/system_settings_repository.dart` serializes values into the existing `app_settings` table, validates the enabled actor and role, and stores a local audit record transactionally.
- `features/settings/presentation/system_settings_screen.dart` previews drafts, commits on Save, and restores persisted state on Cancel.
- `app/providers.dart` owns the provider that loads and previews the model.
- `app/navigation/app_route_registry.dart` supplies route metadata and minimum role.

Settings use namespaced `system_settings.*` keys, an independent settings-model version, and safe defaults on invalid data. They are device-local and deliberately do not create sync outbox events. Do not copy secrets, service credentials, publishable keys, or staff credentials into this settings model.

## 7. Required tests and review

For each feature, add the smallest meaningful test set:

- Domain boundary/date/money validation tests where rules exist.
- Repository success, rejection, transaction rollback, audit and outbox tests for mutations.
- Widget tests for loading, empty, error, permission, and responsive states.
- File-backed persistence test for restart-sensitive behavior.
- Migration test on a copy if a schema change is required; never reset a populated database.

Then run `dart format`, `flutter analyze`, the relevant tests, the complete `flutter test` suite, and a Windows Release build. Do not install over `dist/TOP-GYM` unless a separate release request authorizes a staged, verified replacement.
