# Member management corrections — 1.0.28

The owner/manager's existing finance authorization is checked in GymRepository,
not inferred from a visible button. The active branch still scopes member and
subscription access. No SQLite migration is required (schema remains v7).

## Editable fields

* Profile: name, Egyptian unique phone, notes; member code and registration date
  can now be corrected with a mandatory reason. UUID and QR token stay stable.
  Codes are unique case-insensitively, 1–40 ASCII letters/digits/underscore/hyphen.
* Purchased subscription: an explicit correction dialog loads the stored snapshot.
  Package, type, start, original price and discount are editable. End date and final
  price remain calculated. An unchanged type keeps its purchased duration even if
  the catalog has since changed. An unchanged package keeps its purchased name.
* Status: use cancellation/restoration actions. Payment/refund/balance totals remain
  derived from the ledger; use payment, refund and adjustment actions to change them.

## Transaction boundaries

Profile writes, audit and outbox commit together. Subscription correction updates
the same subscription UUID with an expected row version, increments that version,
and records the complete old/new snapshots plus reason in audit/outbox. It never
creates a replacement subscription or changes payments, refunds, freezes or visits.
It rejects unavailable new catalog combinations, overlap with booked memberships,
dates excluding existing attendance/freezes, and prices creating a negative ledger
balance. Refund the excess through the separate audited workflow first.

A committed subscription correction is separate from an unsaved profile draft;
cancelling that profile draft does not undo the already committed correction.

## Cloud boundary (not verified/enabled)

The new `subscription.correct` outbox operation and extended member identity
corrections are LOCAL functionality. Hosted sync remains disabled. Before enabling
sync, extend the PostgreSQL canonical RPC allowlist/validation to accept these
operations, map Drift snapshot JSON fields, enforce the same version, overlap,
catalog and ledger rules, and verify idempotent replay on Development. Existing
hosted RPCs must not acknowledge these changes without canonical application.
No hosted SQL or configuration was changed in this task; no pending operations
were cleared or transmitted.

## Presentation

Six accessible icon/label tabs wrap on normal desktop sizes. Short windows use
a controlled horizontal strip to leave space for scrollable content. History cards
move their action group below multiline text on compact windows. Transaction forms
share a constrained dialog, scrollable body, fixed footer, labeled controls and
field validation. Details refresh their SQLite summary after mutations.
