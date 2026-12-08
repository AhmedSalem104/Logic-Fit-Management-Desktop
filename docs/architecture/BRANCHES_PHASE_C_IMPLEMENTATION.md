# Branch Context and Local Administration — Phase C

**Date:** 2026-11-24  
**Schema:** Drift v7 (no schema migration in this phase)  
**Cloud:** No Supabase connection, migration, or data upload.

## Implemented

- Added an authenticated branch-session controller. It loads only branches the current employee can access, selects an active branch, and persists that preference under `branch.active.<user-id>` in the existing `app_settings` table. The preference does not grant access.
- Added a compact active-branch picker to the persistent application header. Switching branches refreshes branch-dependent repositories/providers while retaining the shell and screen state.
- Bound `GymRepository` to the selected branch and authenticated session. Repository access checks now reject actor/session mismatches and verify branch grants. Member index/detail/lookup, attendance visits, dashboard KPIs, period analytics, alerts, collections, and balance aggregates are scoped to the branch.
- Member creation stamps the active branch and optionally selected section inside the existing registration transaction. Member operation audit/outbox rows include the branch ID. Existing phone normalization and global uniqueness remain unchanged.
- Added the Settings tab for local branch/section management. Owners can create/edit branches, activate/deactivate, archive/restore without deleting history, manage section availability, and grant/revoke employee access. Managers can classify members only in an assigned active branch. Staff cannot perform this classification action.
- Added an optional section field to member registration, a Members section filter (including unclassified), and a contextual member action for changing section. Section classification remains optional; the historical members stay unclassified.
- Added focused repository and widget tests for branch scoping, dashboard aggregates, cross-branch phone uniqueness, role authorization, audit events, branch creation, and member classifications.

## Data and synchronization safety

No schema migration was required. Branch preferences use the existing key/value settings table. The real SQLite database was not opened by tests, reset, migrated, or copied. Branch CRUD/grant/classification actions write local audit records transactionally but do not add unsupported cloud outbox operations. They will remain local until canonical server-side branch operations, idempotency, RLS, and reconciliation are implemented. The sync timer/configuration was not changed. Existing outbox operations are not replayed, cleared, acknowledged, or uploaded.

Regular supported member/domain outbox events now contain the active `branch_id` both in the Drift row and event payload. This applies to newly created events only; historical pending payloads remain byte-for-byte unchanged.

## Verification

`test/branch_context_test.dart` verifies branch preference persistence, branch-scoped member summaries and attendance lookup, global phone uniqueness, section assignment, inactive-branch write rejection, lifecycle audit records, dashboard aggregation, and period analytics. `test/branches_settings_panel_test.dart` verifies that the owner can create a branch from Settings and that the three optional sections and audit record are persisted. `test/branch_authorization_test.dart` continues to verify the v7 bootstrap and owner/manager/staff authorization rules.

Full-suite and Windows Release results are recorded in the task completion report and permanent release manifest when a validated build is installed.

## Remaining branch limitations

- Branch CRUD and section administration are local-only; hosted Development canonical operations and cloud reconciliation are not implemented or verified.
- The current permission model remains owner/manager/staff plus branch grants; a configurable granular permission matrix is not part of this phase.
- Branch transfer of an existing member is deliberately not exposed because historical branch attribution, phone uniqueness, subscription ownership, and financial reconciliation need an explicit transfer workflow.
