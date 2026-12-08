# ADR-0001: Offline-first local source of truth

- Status: accepted for v1.
- Context: one gym PC must continue member, payment, freeze, and attendance work when disconnected.
- Decision: Drift/SQLite is the local operational source of truth. Each repository mutation writes business rows, an immutable audit row, and a sync outbox row in one database transaction. Cloud delivery is deferred and cannot affect local commit success.
- Consequences: local schema migration, WAL-safe backup/restore, per-device operation ordering, and reconciliation must be designed. A restored outbox must retain operation identity. Cloud is not a backup.
