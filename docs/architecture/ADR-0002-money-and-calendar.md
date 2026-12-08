# ADR-0002: Money and calendar representation

- Status: accepted for v1.
- Money uses integer piasters; EGP 350.00 is 35000. Subscription dates are inclusive date-only values. Timestamps are UTC instants, with business dates calculated for Africa/Cairo. Month addition clips to the target month's last date before subtracting one day; the chosen Jan 31 result is documented in `README.md` and tested.
- Rationale: integer arithmetic avoids currency rounding drift; separating dates from timestamps avoids UTC midnight shifts in Cairo business rules.
