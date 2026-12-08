# Assistant and Navigation Architecture

This implementation is local-first and reuses the Flutter application's existing screen switcher and permission model. It does not add a second router, a new Drift table, or Sync Outbox writes.

## Sources of truth

- `AppRouteRegistry` owns route IDs, existing destinations, sidebar labels, groups, and route permission codes.
- `LocalStaffSession` supplies effective permission checks. `NavigationService` filters search results using the caller's effective permission set.
- `AssistantActionRegistry` is an allowlist for form-opening or navigation shortcuts. Its handlers are supplied by the application shell; the registry itself cannot write business data.
- `SystemKnowledgeRegistry` adds versioned Arabic and English route-purpose descriptions and search aliases without redefining route paths.
- `GuidedWorkflowRegistry` defines five permission-gated guides: member registration, expense registration, attendance check-in, attendance check-out, and session registration. The first two retain the previously verified end-to-end status; the additional workflows have wired targets and repository-success events with definition/progression tests. `GuideTargetRegistry` maps stable target IDs to widget keys and `LayerLink`s.
- `AssistantWorkflowRuntime` holds the active in-session workflow. A flow's terminal step advances only after the corresponding existing save handler emits its success event.
- `AssistantLocalPreferences` stores account-scoped presentation preferences in `SharedPreferences`. It is not a business-data store and is never written to SQLite or Outbox.

## Adding a route

Register the route once in `AppRouteRegistry`, connect its existing permission code and screen-switcher handler, then add a `SystemKnowledgeRegistry` entry with reviewed Arabic/English purpose text and aliases. The route/knowledge parity test flags missing and duplicate entries. Do not place a second route or permission table in the assistant.

## Adding an assistant action

Add an allowlisted `AssistantActionDefinition`, declare every existing effective permission needed to open its target, then pass the corresponding shell handler through `AssistantActionRegistry.available`. Keep write operations inside the existing form, repository, transaction, audit, and synchronization path. Never let model or user text invoke an arbitrary callback, SQL statement, or repository method.

## Adding guided UI targets

Give the widget a stable target ID and explanatory text; use a `GlobalKey` and `LayerLink` through `GuideTarget` where anchoring is required. Register targets only in visible, authorized flows. Emit completion events from the existing confirmed-success branch, never from a button press. Add tests for missing/duplicate targets, permission filtering, invalid/canceled saves, and successful completion.

## Provider boundary and data safety

`AssistantProviderAdapter` is the extension boundary. `LocalOnlyAssistantProvider` explicitly reports that cloud generation is unavailable; local routing, route-purpose help, and registered guides do not require a provider. No API key is stored or sent, and no member, financial, or health record is placed into an external request.

## Coverage verification

`AssistantKnowledgeCoverage.report()` reports route-purpose coverage, permission mappings, action counts, workflow counts, and the deliberately incomplete field/action/workflow scope. `test/assistant_navigation_foundation_test.dart` checks route parity, Arabic/English intent examples, permission gating, unique stable targets, and success-event completion. Route-purpose coverage must not be described as complete screen, field, validation, or business-process coverage.

## Local record search and record-level destinations — 2026-12-02

The command palette's existing permission-filtered search now covers 19 registered record entity types: members; packages, membership types, and prices; exercises and foods; expenses; session prices; workout and nutrition plans; owner-visible employee identities; and report records for attendance, sessions, freezes, subscriptions, collections, refunds, financial adjustments, and outstanding balances. It reuses the corresponding branch-scoped report, expense, program, training-catalog, session-price, and user-access repositories. The search service applies effective route permissions before invoking a category, validates each result's entity type and destination, rotates bounded categories fairly, requires two normalized characters, and keeps the existing debounce, result limit, and stale-response protection.

Selection now carries a stable entity type and ID through the existing internal screen switcher. The target screen uses its existing detail surface or selects/highlights the exact item: member profile, package/type/price details, exercise/food details, expense details, program details, employee details (owner only), report row/filter, or session-price card. Report navigation includes the selected report kind and exact row ID. Targets re-check route and relevant permissions; repository-backed details re-check branch and record availability. Session prices use the active branch's `SessionsRepository` and highlight the matching price card without opening an editor or changing data.

The current implementation count is 19 registered record entity types. This is measured implementation coverage, not proof that all searchable entities in the product have been discovered. Store records and other undiscovered types remain outside the registry. Direct record-selection UI tests cover members, catalog records, expenses, food and exercise items, workout/nutrition plans, employee details, and report row filtering; session-price selection and every report kind still need dedicated end-to-end coverage.

The broader assistant remains deliberately partial: 27 route-purpose notes, seven allow-listed quick actions, two verified end-to-end workflows, and eight workflow targets. Screen sections, tabs, forms, fields, dialogs, validation/business rules, every applicable action/workflow, conversation persistence across restart, and an external AI provider are not complete. No cloud provider is configured. Local business operations continue to use existing services and permissions. No SQLite schema, business record, Sync Outbox, or cloud configuration was changed.

## Attendance guidance extension — 2026-12-02

The registry now also contains `attendance.checkin` and `attendance.checkout`, gated respectively by the existing effective check-in and check-out permissions. The stable target IDs are `attendance.lookup.panel` and `attendance.recognized.action`; both are attached to the existing lookup and recognized-member surfaces. Successful member lookup/selection and repository-confirmed check-in/manual check-out results emit workflow events. A click by itself cannot complete the terminal step. A unique lookup advances selection only after a verified match; ambiguous matches require user selection. The intent classifier recognizes Arabic and English check-in/check-out requests and starts the corresponding workflow through the existing assistant session.

Current registry totals: four guided workflows and ten unique guide target IDs. The test suite validates permission gating and event progression. A dedicated automated assistant-launch-to-terminal-save desktop flow is still outstanding, as is broad application-wide workflow and target discovery.
## Session registration guidance — 2026-12-02

The registry now also contains `session.registration`. It uses the existing Sessions screen and session form, and requires both the registered `sessionsCreate` and `dashboard.addSession` permission codes. Stable target IDs cover the existing Add Session button, active price selector and submit action. The form-open event is emitted only after the dialog is presented, and the terminal event only after `SessionsRepository.register` succeeds. The classifier supports Arabic and English session-creation requests. Session form/repository behavior and event progression have tests; a dedicated assistant-start-to-save UI integration test is still outstanding.

Current runtime registry: five guides and thirteen unique stable targets. The count is not the full population of applicable workflows or explainable controls in the application.