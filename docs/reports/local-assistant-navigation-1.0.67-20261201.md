# Logic Fit local assistant and navigation coverage

Date: 2026-12-01  
Application version: 1.0.67  
Coverage source: `AppRouteRegistry`, `SystemKnowledgeRegistry`, `AppPermissionCatalog`, `AssistantActionRegistry`, and `GuidedWorkflowRegistry`.

The machine-readable summary is in `logic-fit-assistant-inventory-1.0.67.json`. The detailed route, action, and workflow registries remain the runtime source of truth; the report deliberately marks field and workflow discovery as partial instead of inferring behavior from widget labels.

## Verified inventory

- The central application route registry contains 27 destinations. The local screen registry contains reviewed Arabic/English purpose notes and search aliases for all 27 (27/27 route-level coverage). A focused regression test compares the two registries and checks route-name uniqueness.
- Route access is checked against the session's effective permission codes through the existing route permission mapping. Assistant actions are separately allow-listed and require their declared effective permission codes; route navigation still passes through the existing internal screen switcher and guards.
- Seven registered Quick Create/navigation actions are available: member form, expense form, session form, attendance screen, subscription renewal list, workout-plan module, and nutrition-plan module. These actions open existing forms or destinations; they do not save business data independently.
- Two end-to-end guides are registered: member profile registration and expense registration. Eight stable widget targets are instrumented across the member and expense forms. Completion requires each existing successful save result; invalid, canceled, and failed saves do not complete either guide.
- The Settings screen has an Assistant and Navigation tab backed by user-scoped `SharedPreferences` for local help/launcher visibility and motion, contextual suggestions, favorites, recents, hover expansion, compact density, and expanded width. Sidebar pin state is also user-scoped. Preferences are not written to Drift/SQLite or Sync Outbox.
- The sidebar shows a read-only pending-operation count and sync state only for users with settings-view permission. It reads through the existing settings repository and never acknowledges, clears, retries, or modifies Outbox records.
- Assistant conversation text is retained in memory per account for the current application session and remains available when the assistant is closed/reopened or routes change. It is not written to disk.
- A provider-independent adapter interface exists, with an explicit local-only provider that reports cloud generation as unavailable. No cloud AI provider is configured or contacted.

## Coverage boundaries

The 27/27 figure is route-purpose coverage only. It is not complete product coverage. Dialogs, tabs, individual fields, every button/action, all business rules and validations, report filters, all roles, and all error codes have not been exhaustively inventoried or verified. Only eight UI targets and two guided workflows are instrumented. Search supports registered screens and the seven registered actions; record/entity search is not implemented. Explain Screen uses the route-level knowledge entry. Explain Element works only for the eight registered targets. Context currently includes the active route and effective permissions; selected records, branch context, and per-tab/form validation context are not comprehensively registered.

Notification counters beyond the read-only sync count are not implemented. Conversation history does not survive application restart and there is no multi-conversation archive. Local intent handling is deterministic and limited to registered phrases/aliases. The provider adapter is a future integration boundary only; AI generation, streaming, cloud settings, credentials, and cloud privacy policy are not implemented. Workflows for subscription, attendance, session, training, nutrition, employee, role, reports, and settings still need stable targets and verified completion signals before they can be presented as interactive guides.

## Safety and data integrity

No SQLite schema or migration was added. No database business writes are made by the assistant. Existing forms, repositories, validation, permissions, and transaction behavior remain the authority. The only database-related assistant display is a read-only call to the existing pending-operation count query. No Supabase configuration was enabled or changed.

## Verification and continuation update — 2026-12-01

The foundational route-purpose inventory remains 27/27 route destinations, not full application coverage. Current verified registry counts are five navigation groups, 27 central route destinations, 27 route-purpose entries, seven allow-listed actions, two end-to-end guides, and eight stable guide targets. Tabs, forms, fields, buttons, dialogs, business rules, error categories, and all applicable workflows have not been exhaustively inventoried or counted.

Global record search now covers members, packages, membership types, and prices through existing branch-scoped report queries. Effective route permissions filter categories before query construction, and catalog-kind filters are enforced in SQL before both aggregate counts and result rows are read. Search is debounced by 250ms, requires two normalized characters, caps results at ten, ignores stale responses, and exposes only member name and membership code. Selecting a result opens its existing module; individual record selection/deep-link restoration and other entities remain outstanding.

Regression findings:

- Notifications are informational and click through to underlying controls. `OverlayEntry.remove()` now runs before disposal even when the owning overlay has already unmounted. A widget test verifies click-through and dismissal during overlay teardown.
- The Reports tab and custom-period localization acceptance flow passes. The test scrolls the tab into view before tapping. No persistent pointer interception reproduced. Remaining `AbsorbPointer` uses protect the selected target in Explain Mode and intentionally disabled store controls.
- The responsive training catalog test had awaited filesystem work inside Flutter's fake-async widget-test zone. It now uses an in-memory `TrainingImageStorage` for the UI test; storage/repository tests still cover file persistence. No timeout was increased.
- The Windows acceptance test now addresses current screen keys and workflows, scopes form edits to the active dialog, and matches RTL-isolated formatted values. It uses an isolated temporary SQLite database.

Verification on the current source:

- `dart format`: passed.
- `flutter analyze --no-pub`: passed, no issues.
- `flutter test --no-pub`: 272 passed, 12 skipped. Skips require disposable historical database fixtures, tenant-import paths, a local Supabase stack, or reviewed media-import fixtures.
- `flutter test integration_test/desktop_acceptance_test.dart -d windows --no-pub`: passed, one isolated Windows acceptance workflow after catalog-search SQL filtering.
- Focused assistant record-search and navigation foundation tests: passed.

The previous Release artifact hashes recorded in this report are from an earlier source state and do not validate the current changes. No Release build or installation was performed for the current source. The installed application, SQLite database, and Sync Outbox were left untouched. No migration was added, no Outbox operation was changed, and Supabase remains disabled. Profile-mode performance measurements were not taken.

The approved full-system assistant/navigation scope remains incomplete. Outstanding work includes exhaustive screen/field/action/permission discovery, comprehensive knowledge coverage, remaining guided workflows and stable targets, expanded action registry, most record categories, restart-persistent multi-conversation history, and broader sidebar completion auditing. The current counts must not be described as complete product coverage.

## Continuation implementation update — 2026-12-02

This update supersedes the earlier four-category search status. The existing local record search and internal screen switcher now handle 19 registered entity types: members, packages, membership types, prices, exercises, foods, expenses, session prices, workout plans, nutrition plans, employee identities (owner only), and report records for attendance, sessions, freezes, subscriptions, collections, refunds, adjustments, and balances. Search continues to use existing repositories and permission/branch checks, caps and rotates category results, and rejects stale search completions. Stable record IDs and entity types are passed to the target screen; the existing record detail surface is opened or the exact report row/session-price card is selected. No new business storage or route definitions were added.

The Windows acceptance fixture was corrected to place an overdue visit's membership start on the simulated check-in's Cairo business date. Its later dashboard visit assertion now compares against actual visit rows for the current Cairo business date. The eligibility logic was not changed. The isolated Windows acceptance workflow now passes end-to-end.

Current verification after the implementation:

- `dart format`: passed for changed Dart files.
- `flutter analyze --no-pub`: passed with no issues.
- Focused record-search and exact-record-selection tests: passed.
- `flutter test --no-pub`: passed, 279 tests passed and 12 skipped.
- `flutter test integration_test/desktop_acceptance_test.dart -d windows --no-pub`: passed, one isolated Windows acceptance workflow.
- The 12 skipped cases require disposable historical SQLite copies, explicit tenant-import or media fixtures, or an isolated local Supabase test stack; they are not counted as passed. Their fixture-specific gate is not part of the configured normal suite run.

Coverage remains partial and is reported without claiming exhaustive discovery: 27 route-purpose notes; seven allow-listed actions; two end-to-end workflows; eight stable workflow targets; 19 implemented record entity types. A complete product-level denominator for tabs, dialogs, forms, fields, buttons, validation/business rules, roles, errors, and workflows has not been established. Dedicated end-to-end selection coverage is narrower than the 19-type search registry; session-price selection and each report kind still need separate full-screen tests.

Conversation persistence across application restart is still not implemented. The available provider is local-only; cloud AI remains unconfigured and requires approved credentials/data policy. Flutter profile-mode performance measurements were not taken. The full Smart Sidebar/assistant specifications remain outstanding beyond the previously implemented navigation preferences, command palette, local help, and current record-search expansion.

No SQLite migration, real business data, Sync Outbox row, Supabase configuration, Release artifact, or installed application was changed by this continuation. No Release build or installation was performed because the approved scope and release verification are not complete.

## Latest continuation — 2026-12-02 (secure conversation and guide persistence)

Implemented persistent assistant history using a Windows DPAPI adapter backed by Win32 FFI. A first version used `flutter_secure_storage`; the Windows Debug build exposed its missing ATL header dependency (`atlstr.h`). That plugin was removed, and the adapter now stores only DPAPI ciphertext in user/workspace-scoped preference entries. Per-record entropy prevents ciphertext from being moved between scope keys. The protected store test passed on Windows. Plaintext history is not written to SharedPreferences, SQLite, or Sync Outbox. Protected persistence on non-Windows targets remains unsupported by this adapter.

The persistent shell now records the active workflow ID and step on guide state changes, including when the assistant dialog is closed. It restores a saved workflow paused only after checking the current registered workflow, current permissions and route. Completion events are not restored; the user must explicitly resume. The shell test verifies that a new shell/session restores the saved step paused, while the assistant UI test verifies the resume action navigates to the workflow route. Conversation history supports restore, new, continue, delete, clear, and the persistence preference.

Latest verification: `flutter analyze --no-pub` passed; `flutter test --no-pub` passed 330 tests with 12 skipped; isolated Windows Debug acceptance passed in 1m26s. The 12 skips remain unrun and are classified in the master inventory: seven historical database-copy migration cases, two member/staff photo migration fixtures, one local Supabase stack, one tenant import fixture, and one training-media import fixture (the exact test-file ledger is in the JSON inventory). These tests are not counted as passed. The sidebar active-page golden was refreshed after visual inspection showed only eight color-rounding pixels changed at a gradient edge; the focused and full suites then passed.

Current tested counts are 33 guided workflow definitions, 90 workflow target IDs, 18 action definitions, 25 searchable record categories, 330 passing Flutter tests, and 12 skipped tests. These remain registry/test counts, not exhaustive product coverage. Flutter Profile-mode performance measurements remain outstanding. Full module/control/permission coverage remains partial; the Catalog parity task is still next. No Release build, installation, database migration, business-data write, Sync Outbox edit, or Supabase activation occurred.

Skipped-test ledger for the 12 skipped cases (none counted as passed):

- Alpha v3 copy migration: `TOP_GYM_ALPHA_MIGRATION_COPY` disposable v3 copy absent.
- Alpha v15-to-current migration: `TOP_GYM_ALPHA_V16_MIGRATION_COPY` disposable v15 copy absent.
- Branch v6-to-v7 migration: `TOP_GYM_BRANCH_V7_MIGRATION_COPY` isolated v6 copy absent.
- Staff v9-to-v10 migration: `TOP_GYM_USERS_V10_MIGRATION_COPY` disposable v9 copy absent.
- Local Supabase sync integration: isolated local Supabase credentials/stack not configured.
- Member-photo v12 migration: `LOGIC_FIT_MEMBER_PHOTO_MIGRATION_COPY` absent.
- Staff-photo v13 migration: `LOGIC_FIT_STAFF_PHOTO_MIGRATION_COPY` absent.
- Permission v10-to-v11 migration: `TOP_GYM_ALPHA_V11_MIGRATION_COPY` disposable backup absent.
- Session v7-to-v8 migration: verified `LOGIC_FIT_V7_BACKUP` fixture absent.
- Store v8 persistence migration: verified v8 backup fixture absent.
- Tenant import integration: explicit source and destination fixture paths absent.
- Training media import integration: disposable database, manifest, and image-root fixtures absent.

## Continuation implementation update — 2026-12-02 (attendance guidance)

Added two permission-gated interactive workflows using the existing attendance screen, repository and guide overlay: `attendance.checkin` and `attendance.checkout`. Each uses the stable targets `attendance.lookup.panel` and `attendance.recognized.action`. The registered events progress the guide only after a non-empty member lookup, member selection (or a unique match), and a successful repository operation. Check-out emits its terminal event only when `manualCheckout` confirms the visit closed; a failed, canceled, unauthorized, already-closed, or automatically closed result does not claim a successful guided check-out.

The local intent classifier now recognizes Arabic and English check-in/check-out requests and launches the appropriate registered guide, subject to the corresponding effective attendance permission. Tests cover intent classification, permission filtering, target ID uniqueness, and event-gated completion. The existing Windows acceptance workflow also passed against the current source, but it does not yet automate starting the guide from the assistant and completing every guide step end to end.

Current verified counts are 27 route-purpose notes, 7 registered actions, 4 registered guided workflows, 10 stable guide target IDs, and 19 registered record-search entity types. Counts for total applicable screens beyond the route registry, tabs, dialogs, forms, fields, buttons, business rules, validation rules, permissions by role, workflows, and explainable targets remain undiscovered; these counts are not full-product coverage.

Verification after this change: `dart format` and `flutter analyze --no-pub` passed; the focused assistant/navigation foundation test passed all 9 cases; `flutter test --no-pub` passed 282 tests with 12 skipped; and the isolated Windows Debug acceptance test passed (one workflow). The 12 skips still require isolated legacy database/media/import fixtures or a local Supabase stack, as itemized above. No profile-mode performance measurements were taken. No Release build or install was performed. No SQLite migration, business data, Sync Outbox record, or Supabase configuration was changed.
## Continuation implementation update — 2026-12-02 (session guidance)

Added `session.registration` using the existing Sessions screen, `showQuickSession` form, `SessionsRepository.register`, and success return. The guide targets the existing Add Session button, active-price selector and submit button. Opening the form is observed after the dialog is launched; the final event is emitted only after the repository registration completes. The workflow requires both `sessionsCreate` and `dashboard.addSession` effective permissions (as well as permission to open the existing route). The local intent classifier recognizes Arabic and English add/record session requests and starts this guide. Existing session receipt, collection, shortfall, visit, validation, idempotency and synchronization behavior remains authoritative.

Current registered counts: 27 route-purpose entries, 7 registered assistant actions, 5 guided workflow definitions, 13 stable guide-target IDs, and 19 record-search entity types. The five registered guides are member registration, expense registration, attendance check-in, attendance check-out, and session registration. Their definition/event gating, intent matches, target IDs and permission conditions are covered by the assistant foundation tests. The application test suite and Windows acceptance test pass, but there is not yet a dedicated full UI test that starts each guide from the assistant and carries it through an actual successful write. This does not establish full workflow or target coverage.

Latest verification on this source: `dart format` and `flutter analyze --no-pub` passed; the assistant foundation suite passed 10 tests; session repository/widget tests passed; `flutter test --no-pub` passed 283 tests with 12 fixture-dependent skips; and the isolated Windows Debug acceptance workflow passed (1m28s). No profile-mode measurement, Release build, or install was performed. SQLite schemas, business records, Sync Outbox, and Supabase configuration were not changed.

## Continuation implementation update — 2026-12-02 (Store module)

Extended the existing Store module rather than adding a parallel navigation or data layer. The nine registered Store routes now have bilingual contextual knowledge covering the verified screen sections, available information, actions, filters, and material business rules. Existing Store repository queries now back six global record-search categories: products, customers, suppliers, sales, purchases, and returns. Queries remain bounded and branch/actor scoped; effective route and Store permissions are checked before search. Results carry the stable record ID to the existing Store screen, which opens the corresponding existing inspector. A UI acceptance test confirms that a product result opens that exact product's SKU detail surface.

Added six allowlisted Store quick actions: five open the existing product/customer/supplier/sale/purchase forms, and one opens the existing returns screen. Added five permission-gated Store guides for product, customer, supplier, sale, and purchase registration. Their stable targets are attached to the real controls and forms, and guide completion follows the existing repository-success event; canceling a form cancels only its matching guide. These guides have registry, target, permission, and UI-target tests, but they are not yet all covered by assistant-launch-to-success Windows end-to-end tests. Return creation and the rest of the Store inventory/count/transfer actions are not represented as guides.

The Catalog routes (packages, membership types, and prices) now also provide bilingual contextual explanations for their verified sections, fields, actions, filters, and validation/history rules. The knowledge test verifies the required explanation sections and the catalog-specific duration and price-history rules. This improves Explain Screen coverage for those routes but does not register every individual Catalog control as an Explain Element target or add Catalog guided workflows.

The current runtime counts are 27 route-purpose entries (12 routes now have structured section/field/action/filter/rule explanations), 13 registered actions, 10 guided workflows, 30 unique workflow target IDs, and 25 searchable record categories. Relative to the supplied 5/13/7/19/283 baseline, the verified registry/test counts are now 10/30/13/25/289 (workflows/targets/actions/search categories/passing tests). These are registry counts, not an exhaustive denominator for all application screens, controls, business actions, or searchable record types. The 25 current search IDs are: `member`, `plan`, `type`, `price`, `exercise`, `food`, `expense`, `sessionPrice`, `workoutPlan`, `nutritionPlan`, `employee`, `report:attendance`, `report:sessions`, `report:freezes`, `report:subscriptions`, `report:collections`, `report:refunds`, `report:adjustments`, `report:balances`, `storeProduct`, `storeCustomer`, `storeSupplier`, `storeSale`, `storePurchase`, and `storeReturn`. Search tests cover permission and route binding for all six Store types; exact record-detail selection currently has a direct UI assertion for products, while every Store entity still needs its own exact-selection verification.

Verification after Store and Catalog knowledge changes: the focused assistant/Store tests passed 40 tests; the complete `flutter test --no-pub` run passed 289 tests with 12 skipped; `flutter analyze --no-pub` passed with no issues; and the isolated Windows Debug acceptance workflow passed after its database-commit wait correction. The first acceptance run observed the catalog price before its asynchronous repository save had committed. A second run confirmed the correct 12,400 minor-unit result after the commit completed. The acceptance assertion now waits for that exact persisted value, retaining the original expected amount. The 12 skipped tests remain fixture-dependent and are itemized above; they are not counted as passing.

No Flutter profile-mode performance measurement, Release build, installation, conversation persistence, cloud AI configuration, complete module inventory, or full Smart Sidebar audit was performed. No SQLite schema, business data, Sync Outbox operation, or Supabase configuration was changed. Release and installation remain pending because the broader approved functional-coverage scope is incomplete.
