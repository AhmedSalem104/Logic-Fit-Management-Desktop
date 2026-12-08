# TOP GYM parity close-out — 2026-11-21

## Result

The current parity matrix contains **17 approved action rows: 17 implemented and locally verified, 0 Missing, 0 Partial and 0 Blocked**. This is a local implementation result, not a production-readiness claim. The Windows Alpha, local SQLite, local Supabase stack and Flutter Web owner view were verified; hosted development enrollment, hosted browser auth/CORS and production operations remain unverified.

Reference audit commit: `783cdcc3715713046baa2f9b63ad811fb7479c80`.

## Implemented scope

- The five Windows work areas cover Dashboard, Members, Attendance & Checkout, Packages & Pricing, and Membership Types.
- Member workflows include searchable/filterable/sortable/paged index; details and histories; registration, edit and renewal; installments; refunds and reasoned adjustments; freeze/resume with the three-use lifetime quota; archive/restore; QR display; subscription/payment previews; and refresh after mutations.
- Catalog workflows include database-backed package, membership-type and plan-price create/read/update/delete-or-archive/activate/deactivate operations, authorization, audit records and transactional outbox events. Purchased subscriptions retain historical plan, duration, date, price and discount snapshots.
- Attendance includes member-code/QR-token lookup, daily duplicate protection, predefined authorized override reasons, staff attribution, manual checkout and due-visit reconciliation exactly 60 minutes after check-in, including restart recovery.
- Local authorization is checked in the repository/domain path as well as the interface. Staff cannot perform finance operations. The Windows acceptance test verifies a denied staff financial write does not create a member.
- Supabase canonical operations run in a transaction before receipt acknowledgment. The local integration test compares SQLite member/subscription/payment values to canonical PostgreSQL rows, exercises sequence ordering, duplicate replay, retry, owner-scoped reads and owner direct-write denial.
- Flutter Web now routes to a read-only owner portal with Supabase sign-in, RLS-filtered organization selection, overview/member/attendance views, search/refresh, session clearing on sign-out, responsive table/card layout and no write controls. It uses Cairo business dates and fails closed when build-time Supabase configuration is absent.

## Verification results

| Check | Result |
|---|---|
| `flutter analyze` | Passed; no issues. |
| `flutter test --reporter compact` | 44 passed; 2 optional environment-gated tests skipped. |
| Alpha-copy migration test | Passed separately against a fresh copy of a preserved schema-v3 database; row counts, payment totals, snapshots, foreign keys and SQLite integrity were verified through migration to schema v5. |
| Local Supabase Flutter integration | Passed separately against the local Docker stack. It validated restored pending-outbox replay, canonical member/subscription/payment operations, ordered updates, duplicate replay, retry, owner reads for an assigned organization and denied owner writes. Credentials stayed in the test process and no key values were printed. |
| `npx supabase test db` (local stack) | Passed: 3 pgTAP files and 87 assertions. No hosted database was contacted. |
| Windows acceptance: `flutter test integration_test/desktop_acceptance_test.dart -d windows --reporter compact` | Passed: 1 native Windows acceptance workflow. It covers first-owner setup, logout/login, staff authorization denial, member create/edit/renew/payment/refund/adjustment/freeze/resume/archive/restore, catalog CRUD, QR/print previews, attendance check-in/duplicate/override/checkout, dashboard totals and restart auto-checkout. The final rerun selected the visible predefined override label and emitted no hit-test warning. |
| Owner portal widgets | Passed: unconfigured fail-closed state; sign-in; organization/member/attendance presentation; sign-out clears visible rows; no edit/add controls. The widget test uses an injected repository; actual RLS behavior is verified separately against local Supabase. |
| `flutter build windows --release --dart-define=TOP_GYM_ALPHA=true --dart-define=TOP_GYM_ALPHA_TEST_DB=true` | Passed. Release executable launched and stayed alive for an 8-second smoke run using a unique temporary SQLite database; `integrity_check=ok`, members=0 and local staff accounts=0. |
| `flutter build web --release` | Passed after the owner portal and responsive table fix. No Supabase URL/key was embedded in this generic build. |

The generic test command reports the Alpha-copy migration and local-Supabase test as skipped because they require explicit external test inputs. Both were enabled and passed separately during this close-out.

## Deliverables and evidence

- Windows Alpha executable: `dist/TOP-GYM-Alpha-Parity-20261121-Release-03/top_gym_app.exe`. The folder contains its Flutter runtime DLLs and data directory. Previous Alpha release folders were left intact.
- Latest Windows screenshots: `dist/parity-evidence/windows_2026-11-21T16-04-39.919713Z/` (18 images).
- Migration evidence: generated under a unique temporary directory. The preserved Alpha database and its existing records were not reset or used as the E2E database.
- Detailed implementation backlog and evidence: `docs/migration/REFERENCE_PARITY_MATRIX.md`.
- Cloud/environment state: `docs/supabase/README.md`.

Five screen captures: `01-dashboard.png`, `02-members.png`, `03-attendance-checked-in.png`, `04-packages-pricing.png`, and `05-membership-types.png`. Critical dialogs and previews include `06-add-member-modal.png`, `07-member-details.png`, `08-member-qr.png`, `09-subscription-print-preview.png`, `10-edit-member-dialog.png`, `11-renew-subscription-dialog.png`, `12-refund-dialog.png`, `13-payment-receipt-preview.png`, `14-freeze-dialog.png`, `15-member-freeze-history.png`, `16-cancelled-subscription-details.png`, and `17-attendance-override-dialog.png`.

## Differences and limits

- The reference system contains trainer, nutrition, POS/store, inventory, SaaS tenant/branch administration and member-portal features. These remain deliberately outside the approved TOP GYM Desktop scope.
- The attendance QR path accepts a scanned QR token as keyboard input. Camera hardware scanning was not verified.
- Subscription and payment PDF/print previews were exercised; a physical printer was not part of acceptance.
- Hosted Supabase owner provisioning, device enrollment, browser CORS/auth, and full multi-operation sync against a hosted development project were not verified. The hosted branch is marked Production, and no hosted migrations, data uploads or deployment were performed.
- A pre-sync SQLite copy with pending outbox operations was restored and reconciled with local PostgreSQL. Restore of a historical backup captured after partial acknowledgment was not exercised against hosted development.

## Readiness assessment

**Windows Alpha: ready for controlled local evaluation.** It is not certified for production data. **Production: not ready.** Before that assessment can change, provision a separate hosted development target and its owner/device identities, verify browser CORS/auth there, and exercise restore/replay from a partially acknowledged backup against that development target. Production migrations and deployment remain approval-gated. No production credentials are present in this report.
