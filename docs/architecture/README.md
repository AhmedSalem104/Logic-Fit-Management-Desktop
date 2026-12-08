# TOP GYM architecture decisions (Phase 0 baseline)

This file preserves the original Phase 0 business/domain decisions. For the current layer map, architecture audit, settings design, security boundaries, known gaps, and rollback strategy, see [`ARCHITECTURE.md`](ARCHITECTURE.md). For the supported workflow when adding a module, see [`ADDING_NEW_FEATURE.md`](ADDING_NEW_FEATURE.md).

## Product boundary

The Windows Flutter application is the only writer in v1 and must complete daily operations without a network connection. SQLite is authoritative on the gym PC. A later Supabase service will accept authenticated, ordered, idempotent outbox operations and expose a separately authenticated read-only owner projection. This phase does not configure or contact Supabase.

The approved desktop product has five principal views: Dashboard, Members, Attendance & Checkout, Packages & Pricing, and Membership Types. Member registration and subscription entry use centered modal workflows. Owner mobile web remains a separate read-only surface.

## Layers

- `lib/domain`: value rules and deterministic calendar calculations.
- `lib/data/local`: Drift schema, migrations, and SQLite access.
- `lib/data/repositories`: transaction-owning application operations; UI must not write tables directly.
- `lib/data/sync`: local audit and ordered outbox foundations. Transport/authentication are deferred.
- `lib/app`: Riverpod composition and startup.
- `test`: deterministic domain and local database behavior tests.

Every successful business mutation writes its rows, audit event, and outbox event inside one SQLite transaction. Monetary values are integer piasters. UUIDs identify entities and operations. Outbox payloads are versioned and hashed; sequence numbers are monotonic per local database/device.

## Decisions

- SQLite schema version starts at 1. Drift migrations preserve user data; seed data uses stable IDs and insert-if-absent semantics.
- A calendar month is added by clipping the day to the last day of the target month. The inclusive end is one day before that clipped date (so Jan 31 + one month ends Feb 27 in a common year, Feb 28 in a leap year). This follows the specification formula and avoids Dart's overflow normalization into March.
- Catalog schema v4 separates package rows (`membership_plans`), duration definitions (`membership_types`), and package/type prices (`plan_prices`). The approved PDF values seed these tables; future entries are editable database rows, not price-calculation constants. See `catalog-schema.md`.
- A purchased subscription stores immutable package, duration, base price, discount, final price, and dates snapshots. Repricing archives a referenced price and creates a replacement row, so historical subscriptions retain their original facts.
- Calendar date values are stored as SQLite date-only strings. Event timestamps are UTC instants. Cairo business date is supplied by a timezone-aware helper, not derived from UTC date.
- Refunds remain separate from receipts. Refund total cannot exceed the unvoided receipt amount; outstanding includes refunds and only decreases through valid payments or explicit authorized waivers.
- A canceled membership retains all finance rows and snapshots. It stops access at its effective instant; it does not create a refund or write-off.
- Freeze opportunities derive from non-canceled freeze rows across a member's history; maximum is three. Freeze periods do not extend subscriptions.
- Attendance has a unique `(member_id, business_date)` constraint. Automatic checkout time is the scheduled check-in plus 60 minutes, also used during restart reconciliation.
- Override-reason lookup starts empty. The specification marks its proposed values as not approved, so no proposed reason is seeded. An override cannot proceed without an enabled approved lookup row.
- Local staff login credential provisioning and recovery are still unresolved; no insecure default account/password is created.
- Sensitive repository operations validate an enabled local staff account and role. The UI carries the authenticated staff session; repository checks remain authoritative. The current role model (owner/manager/staff) is narrower than a full per-action permission matrix and is not yet complete parity.
- Cairo is bundled in the Flutter project at `assets/fonts/Cairo-Variable.ttf`; the design archive itself remains preserved as a reference.

## Trust boundaries

Desktop UI may request operations but is not trusted to enforce money, overlap, eligibility, actor, or retry rules. The repository/domain layer validates these locally; the future server must repeat validation independently. No secret or service-role key belongs in this project. Read-only owner controls must also be enforced by database grants/RLS.
