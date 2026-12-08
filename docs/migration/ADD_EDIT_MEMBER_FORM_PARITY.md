# Add/Edit Member Form Parity

Updated: 2026-11-22

The Add Member and Edit Member dialogs now share the same three section components (`MemberFormSection`), read-only value fields (`MemberFormValueField`), and responsive row layout (`memberFormResponsiveRow`). Both dialogs use the same Arabic labels for the three primary sections, Cairo theme, density, card spacing, and responsive two-column-to-stacked behavior.

## Field-by-field comparison

| Section / field | Add Member | Edit Member | Edit source / rule |
|---|---|---|---|
| Member Information — Full Name | Empty editable required field | Prefilled editable required field | `members.name`; saved only by authenticated `updateMember` transaction |
| Member Information — Phone Number | Empty editable required field; normalized duplicate rejected on save | Prefilled editable required field; another member's normalized number is rejected | `members.phone`; saved only by authenticated `updateMember` transaction; normalization covers formatting, Arabic-Indic digits, and Egyptian `+20` / `0020` forms |
| Member Information — Membership Code | Generated unique, read-only | SQLite value, read-only | `members.member_code`; immutable during profile edit |
| Member Information — Registration Date | Defaults to Cairo business date | Actual stored registration date, read-only | `members.created_at` rendered as Africa/Cairo date |
| Member Information — Notes | Empty optional field | Actual stored value, editable | `members.notes`; saved with the profile transaction |
| Subscription — Package | Active package selection | Snapshot package name, read-only | `subscriptions.plan_name_snapshot`; never resolved through current catalog price |
| Subscription — Membership Type / Duration | Active type selection and definition | Snapshot type name and duration, read-only | `membership_type_name_snapshot`, `duration_unit_snapshot`, `duration_value_snapshot` |
| Subscription — Start Date | Defaults to today, editable | Stored start date, read-only | `subscriptions.start_date`; corrections require a separate authorized workflow |
| Subscription — Inclusive End Date | Computed using selected type | Stored inclusive end date, read-only | `subscriptions.end_date_inclusive`; not recomputed on edit |
| Subscription — Status | Derived from start date (current/future) | Derived from stored status, dates, cancellation and freeze state | No catalog or profile write changes subscription status |
| Subscription — Current/future/history | One new subscription | All saved subscriptions, current/future first, then history | Each row displays the original price, discount, final price, and dates |
| Finance — Original Price | Current selected package/type price | Purchased subscription price snapshot | `subscriptions.original_price_minor` |
| Finance — Discount Type | None / fixed / percent selector | Stored discount type, read-only | `subscriptions.discount_type` |
| Finance — Discount Value | User entry, validated against base price | Stored fixed amount or percentage, read-only | `subscriptions.discount_value` and its stored type |
| Finance — Final Price | Calculated from current selected price | Stored final price snapshot | `subscriptions.final_price_minor` |
| Finance — Initial Payment | Optional amount entry; zero creates no payment | Not overwritten; actual valid payments are summarized and listed | Existing schema does not identify a payment as “initial”; no such attribution is inferred |
| Finance — Payment Method | Cash/Transfer required only for positive initial payment | Every valid payment method is shown in the ledger | `payments.method` |
| Finance — Collection Date | Required only for a positive initial payment | Each payment's actual collection date/time is shown in Cairo time | `payments.paid_at` |
| Finance — Total Valid Payments | Shows the new initial amount in registration flow | Sum of non-voided payments across member subscriptions | `payments.amount_minor`, excluding voided rows |
| Finance — Total Refunds | None at registration | Sum of refunds linked to valid payments | `refunds.amount_minor`, excluding refunds against voided receipts |
| Finance — Outstanding Balance | New subscription final price less initial payment | Sum of repository-computed balances for all member subscriptions | Uses valid payments, refunds, waivers, and charges through `outstandingMinor` |
| Finance — Adjustments | Not available during registration | Adjustment history and charge total, read-only | Separate audited financial adjustment workflow |

## Loading, validation, and mutation boundaries

Edit opens by immutable member UUID and displays a loading state while it loads the SQLite member, all subscriptions, payments, refunds, adjustments, freezes, attendance, summary status, and outstanding balances. A load error has an explicit retry action. The member profile is prefilled only after the requested SQLite record has loaded.

The only fields saved by the Edit button are name, phone, and notes. The existing repository service performs authentication/authorization checks and writes the member update, audit event, and sync outbox event in one SQLite transaction. Subscription snapshots and finance totals cannot be changed through this form. Renewal, refund, payment, cancellation, restoration, and adjustment remain separate audited workflows.

## Verification references

- Widget/integration regression: `test/member_edit_workflow_test.dart`
- Windows acceptance: `integration_test/desktop_acceptance_test.dart`
- Shared form components: `lib/app/widgets/member_form_components.dart`
- Add form: `lib/app/member_registration_dialog.dart`
- Edit form: `lib/app/members_screen.dart`

