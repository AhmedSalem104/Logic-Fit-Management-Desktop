# Single sessions / day passes — schema 8

## Data flow

Dashboard Quick Session and Sessions Management use `SessionsRepository`.
The repository validates the current local employee and branch assignment in
the transaction. Staff can register and read branch sessions; owner/manager
can approve prices and cancel with an actual refund acknowledgment.
UI permission flags do not authorize a write.

`session_prices` stores one approved price per branch/package, independently
of `plan_prices`. No initial monetary prices are invented. All existing active
packages are available for approval, including future packages. At most one
default is enforced by a partial unique index. Saving the first active price
or disabling the last default selects an eligible replacement when available.
`session_price_changes` keeps before/after snapshots, time and actor.

`single_sessions` stores stable operation UUID, request hash, package/name/price
snapshots, optional visitor information, actor, branch, timestamp, explicit
visit flag, shortfall disposition and cancellation information. No member or
monthly subscription is generated. Changing a catalog price never rewrites
the snapshot. Packages referenced by day-pass prices/history are archived.

## One financial ledger

The existing `payments` table now accepts exactly one source: subscription or
single session. `session_id` is unique; `subscription_id` is nullable. Existing
subscription rows retain every old column value. Existing `refunds` can refer
to a session payment with null subscription ID; branch guards derive its
branch from the payment. Collections reports label the source `single_session`
(localized for presentation). Outbox payloads also carry that source.

Registration atomically saves the session, optional positive payment, audit
and ordered outbox event. The button explicitly acknowledges actual receipt.
Zero collection creates no payment or stored payment method. A repeated
operation UUID with identical input returns the original result; changed input
under the same UUID is rejected. A failed audit/outbox insertion rolls back
the receipt and session together. Retry reuses the draft operation UUID.

Amounts are integer piasters. UI parsing uses decimal digits, never floating
point for input calculations. Collection must be between zero and the approved
snapshot price. Partial/zero collection requires an explicit waiver or
uncollected disposition. **This visitor workflow does not create receivables**:
the existing receivables engine belongs to member subscriptions, and there is
no approved known-customer day-pass credit workflow. Entering a name/phone is
not proof of a known customer. Documented day-pass outstanding is therefore
zero. Subscription receivables and global phone uniqueness are unchanged.

Cancellation is manager/owner only, requires a reason and actual refund
confirmation, retains the session/payment and appends any remaining refund in
the same shared ledger. Repeated cancellation cannot refund twice.

## Reporting definitions

- General daily/period collections: all valid payments, including sessions,
  by actual collection time in Africa/Cairo.
- General net collections: valid receipts minus actual refunds in the selected
  period, each counted once. Verified example: 2000 + 300 - 100 = 2200 EGP.
- Sessions report selection uses **session registration time**, package, actor,
  branch, search and collection state. The branch is the authenticated shell
  selection, never an unrestricted branch text field.
- Count includes selected records; sales value excludes cancelled sessions.
- Collected is valid receipts for those selected sessions; refunded/net describe
  their recorded refund history. For cash movement by refund date, use the
  general Refunds report. Do not treat cohort net as bank cash flow by refund date.
- Average = non-cancelled snapshot sales / non-cancelled session count,
  including free sessions. Counts by package/day include the selected records.
- SQL aggregates drive metrics and package counts. Daily grouping uses UTC-hour
  buckets converted with the existing Cairo business clock, preserving DST
  boundaries without loading whole session records.
- Actual day-pass visits are counted separately from member attendance.
  A day pass does not open a member attendance visit or change member occupancy.
  No identity-based daily uniqueness is claimed for anonymous visitors. The
  existing member one-visit/day and 60-minute checkout policies remain intact.

Sessions History and the dedicated Reports tab share `ReportsScreen`, its
filters, pagination and the same authorized SQL. The shared PDF pipeline
provides branded AR/EN A4 landscape output for the detailed session columns,
preview, saving and Windows print support. Physical printing still depends on
the installed printer and is not inferred from successful PDF generation.

## Migration, offline and rollback

Forward migration 7→8 creates the three session tables, copies existing payment
and refund rows while relaxing only subscription nullability, installs source
and branch guards and reporting indexes. Test both fresh databases and a
verified v7 backup copy. Compare every existing column, row count, integrity,
foreign key and pending operation; do not reset a database.

Session writes append ordered `session_price.update`, `single_session.register`
and `single_session.cancel` outbox operations. They remain pending locally.
No cloud environment is contacted or enabled. Hosted canonical handlers for
these new operations must be implemented/verified before future synchronization
is authorized. Never acknowledge an unsupported event.

The installed bundle is staged and hash-verified, with a pre-install database
backup and binary rollback. Real data is not used in acceptance tests. Schema
migration runs normally on first use of the updated application. Binary rollback
is safe before that migration. After real schema-8 writes, prefer a forward fix;
never restore the old database automatically or discard newly recorded sessions.

## Tests and evidence

`test/sessions_test.dart`, `test/sessions_widget_test.dart`,
`test/session_v8_migration_copy_test.dart`,
`integration_test/sessions_acceptance_test.dart`.
Evidence lives in `dist/.staging/sessions-1.0.34-evidence/`.
