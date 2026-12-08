# Specification alignment and implementation status

Primary source: `../TOP_GYM_PROJECT_SPEC.md` in the project parent folder, version 1.2 dated 2026-11-19. The later approved PDF `../الاشتراكات والباقات - Top Gym.pdf` is authoritative for plan/type durations and the pricing matrix. Subsequent user-approved requirements extend v1.2; the source documents are preserved unchanged. This table records both the governing rule and verified implementation status; it does not imply the complete app is finished.

| Area | Implemented decision |
|---|---|
| Principal views | Dashboard, Members, Attendance & Checkout, Packages & Pricing, Membership Types |
| Packages | `gym_only`, `gym_cardio` are initial editable seed packages; arbitrary future packages are supported |
| Membership types | monthly 1 calendar month; half_month 15 days; quarterly 3 calendar months; semiannual 6 calendar months; annual 12 calendar months; two_month 60 days |
| Initial prices | Gym Only: 350/180/1050/2100/4200/700 EGP; Gym + Cardio: 400/200/1200/2400/4800/800 EGP for the six types in PDF order |
| Catalog persistence | Independent `plan_prices`; active-pair uniqueness; historical referenced rows archived; CRUD audited and outboxed in SQLite transactions |
| Subscription history | Plan/type, duration, date, price and discount snapshots remain on each purchased subscription |
| Subscription assignment | New and renewal subscriptions require active package, active type, and current active pair price; duration and inclusive expiry derive from catalog rows |
| Amounts | Integer piasters; no zero-value payment rows |
| Renewal | Early renewal starts after latest booked end; late renewal defaults to actual renewal date; overlaps rejected |
| Finance | Cash/transfer, installments, authorized discount, separate refunds, auditable adjustments, void instead of editing receipts |
| Freeze | Three lifetime opportunities; active subscription only; within period; no expiry extension; cancellation restores capacity |
| Attendance | One visit/member/Cairo date; manual checkout or automatic close at 60 minutes; restart reconciliation uses due timestamp |
| Override reasons | Mandatory enabled lookup code for expired/frozen eligibility; catalog remains empty until proposed values are approved |
| Sync | Transactional audit/outbox foundation; no server connection or simulated acknowledgements |
| Auth | First-run local Owner setup and PBKDF2 staff login exist; owner/manager financial/catalog authorization is enforced in the repository; granular per-action roles remain incomplete |
| Functional parity | See `../migration/REFERENCE_PARITY_MATRIX.md`; current member details, edit, refund, freeze/resume, cancellation/restoration, QR and print workflows are not complete |

Remaining approved-policy gaps: the override-reason catalog still requires an approved predefined list; local account recovery/role administration; refund-method and receipt policy; QR behavior after automatic checkout; disposition of cancelled-subscription debt. These are documented and are not silently encoded as final policy.
