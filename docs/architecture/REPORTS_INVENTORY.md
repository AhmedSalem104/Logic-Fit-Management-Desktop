# Reports workspace — implementation inventory

Reports is a separate route, not an alias for dashboard analytics. All reads are
authorized against the enabled local employee and selected branch. Owner/Manager
can read financial and audit reports; Staff can read operational reports only.
Catalog is shared across branches and explicitly labeled as such.

| Tab | Date filter | Contents / accounting definition |
|---|---|---|
| Members | Registration instant in Africa/Cairo | Identity, contact, archive state; no deleted history is discarded |
| Subscriptions and renewals | Creation instant | Purchased snapshots, inclusive dates, final sales value; cancelled records labeled, sales are not cash |
| Collections | Actual collection instant | Cash/Transfer, valid and reversed records; total excludes reversed payments |
| Refunds | Actual refund instant | Amount, method, reason, actor; refunds against voided payments excluded from valid total |
| Adjustments | Posting instant | Charge / waiver, reason, actor; signed total, never presented as collected cash |
| Outstanding balances | Subscription start date | Current balance = final price + charges − waivers − valid payments + valid refunds; positive balances only; not a historical balance reconstruction |
| Freezes | Freeze start date | Inclusive period, active/cancelled state, actor; cancellation history retained |
| Attendance | Cairo business date | Member, package, entry/exit, calculated minutes, manual/automatic, override, staff |
| Catalog | Last modification instant, all dates by default | Packages, duration definitions, prices, active/archive state; unknown seed dates shown as “—”, never 1970 |
| Audit | Event instant | Actor, action, entity, ID; private JSON payloads and credentials excluded |

Every tab supports literal text search, status/type tabs, date presets/custom dates,
SQL pagination, refresh, and PDF preview/save/print of **all matching records**.
Printing uses the same authorized query and snapshot as the report, not just the
visible page. Financial totals use integer piasters and SQLite aggregation.
No writes, migrations, outbox operations, cloud connections or sync activation.

Existing screens covered: members, subscriptions, finance, freezes, attendance,
packages, prices, types and branch-scoped history. Branch administration remains
on its own authorized screen; settings/sync diagnostics remain in Settings.
Inventory, POS, trainers and unimplemented modules are intentionally excluded.

Dashboard keeps six today/current-state cards independent from its period filter.
Period net collections = valid Cash + valid Transfer − valid refunds; subscription
sales use stored final prices, not unpaid cash. Current receivables remain current
even when a historical period is selected. Existing aggregate queries are reused.

## Implementation boundaries

- `features/reports/domain/gym_report.dart`: typed report definitions, labels,
  columns, filters, results and money formatting.
- `data/repositories/gym_reports.dart`: a part of the existing GymRepository
  library; enabled-actor/branch authorization, SQL search/count/aggregation and
  paging inside one read transaction. Export is capped at 20,000 matching rows
  with an explicit request to narrow the period; it never silently truncates.
- `features/reports/presentation/reports_screen.dart`: independent route,
  report tabs, cancellable 500ms search, date/status filters, pagination,
  refresh and preview. Re-entering the route refreshes the current query.
- `app/services/logic_fit_print_service.dart`: existing print pipeline extended
  with branded Cairo-font RTL report tables, repeated page headers, page numbers,
  landscape for wide tables and full-filter PDF export.
- `app/dashboard_analytics_panel.dart`: existing aggregates retained; chart order
  and follow-up composition match the supplied reference. Long trends use exact
  sums in 7-day buckets for 46–90 days and 30-day buckets for longer ranges;
  hover labels show the actual bucket boundaries. Negative net collections are
  plotted below the zero baseline. Date labels follow the plotted chronology
  rather than being visually reversed by RTL.

Unknown seeded catalog timestamps render as “—”. SQLite DateTime values are
decoded as seconds and converted to Africa/Cairo, rather than interpreted as
milliseconds (1970). Attendance time uses full local date-time, not date-only.
No historical rows are rewritten by these display corrections.

No schema version change. No cloud calls, secret values, or sync side effects.
Reports do not expose audit JSON payloads. Currency totals remain integer minor
units until display. PDF export rechecks authorization and branch access.
