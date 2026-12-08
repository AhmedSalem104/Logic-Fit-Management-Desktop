# Dashboard KPI and Analytics Definitions

The dashboard is backed by aggregate queries in `GymRepository`; it does not
load complete payment, subscription, or attendance tables into the widget
layer. All money is represented in integer piasters until display formatting.
Reporting day boundaries are produced by `BusinessClock` in `Africa/Cairo`.

## Current membership state

Membership status cards describe the current Cairo business date and do not
change when the period filter changes:

- **Total registered members**: non-archived member records.
- **Active memberships**: members with a non-cancelled subscription covering
  the current business date, inclusive, and no active freeze covering that
  date. Expiring memberships remain part of this count.
- **Expiring soon**: the active subset whose inclusive expiry date is between
  today and today plus seven calendar days, inclusive.
- **Frozen memberships**: members with a covering subscription and an active
  freeze covering today.
- **Expired memberships**: members with subscription history, no current
  covering subscription, and no non-cancelled future subscription.
- **Without an active membership**: total registered members minus active
  and frozen memberships. This includes expired, never-subscribed, and
  future-only members; it is a current-state count, not a period total.
- **No subscription history**: members with no subscription rows.

An approved cancellation is excluded from current eligibility after its
effective timestamp. A subscription expiry date is inclusive.

## Collections and balances

- **Cash / transfer collections**: sum of positive payment rows by payment
  method, grouped by `paid_at` within the Cairo business-day interval, excluding
  voided payments.
- **Refunds**: sum of refund rows grouped by `refunded_at`, excluding refunds
  whose source payment is voided.
- **Net collections**: valid cash plus transfer receipts minus valid refunds.
  These values measure collected funds; an unpaid subscription contributes no
  collection.
- **Selected-period collections**: the same formula over the inclusive date
  filter. The `This month` preset starts at the first Cairo calendar day of the
  month and ends today.
- **Outstanding balance**: per subscription, `max(0, final price + charges -
  valid payments + valid refunds - waivers)`, summed across the member's
  subscriptions. Financial history on cancelled subscriptions is retained.
- **Subscription sales value**: snapshot final price grouped by subscription
  creation time. Rows with no previous subscription are new sales; rows with a
  previous subscription are renewal sales. Sales value is contractual value,
  not collected cash. Refunds affect collections, not this historical sales
  snapshot.

The KPI tiles are therefore explicitly separated into actual collections and
subscription sales. Voided payments are not counted in either the collection
charts or the payment-method distribution.

## Subscription and attendance trends

- Daily new subscriptions and renewals are grouped by `subscriptions.created_at`
  using Cairo day-start and next-day UTC boundaries.
- Package and membership-type popularity use immutable plan and duration names
  stored in subscription snapshots, grouped within the selected period.
- Daily attendance counts use the stored Cairo `business_date`.
- Unique visits count distinct member IDs with at least one visit during the
  selected period; the one-visit-per-day invariant is still enforced by SQLite.
- Manual checkout counts `checkout_type = 'manual'`.
- Automatic checkout counts `auto_estimated` (and recognized legacy automatic
  values); this is distinct from manual checkout.
- Attendance overrides count rows with a selected predefined reason code.
- Current-inside and today's visit cards are current-day state and are not
  relabeled as selected-period metrics.

All chart empty states are based on zero-result aggregate rows; no demo values
are used. Custom period endpoints are inclusive Cairo calendar dates.
