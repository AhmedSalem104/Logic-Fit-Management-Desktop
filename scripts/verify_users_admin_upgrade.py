"""Verify the additive Drift v9 -> v10 users/access migration.

The report contains table counts, accounting totals and hashes only; it never
prints member names, staff identifiers or credential material.
"""

import hashlib
import json
import sqlite3
import sys
from pathlib import Path


def open_readonly(path: Path):
    return sqlite3.connect(path.resolve().as_uri() + "?mode=ro", uri=True)


def tables(db):
    return [
        row[0]
        for row in db.execute(
            "SELECT name FROM sqlite_master WHERE type='table' "
            "AND name NOT LIKE 'sqlite_%' ORDER BY name"
        )
    ]


def columns(db, table):
    safe = '"' + table.replace('"', '""') + '"'
    return [row[1] for row in db.execute(f"PRAGMA table_info({safe})")]


def table_digest(db, table, selected_columns):
    safe_table = '"' + table.replace('"', '""') + '"'
    safe_columns = ",".join('"' + name.replace('"', '""') + '"' for name in selected_columns)
    rows = sorted(
        repr(row).encode("utf-8")
        for row in db.execute(f"SELECT {safe_columns} FROM {safe_table}")
    )
    digest = hashlib.sha256()
    for row in rows:
        digest.update(len(row).to_bytes(8, "big"))
        digest.update(row)
    return len(rows), digest.hexdigest()


def outbox_digest(db):
    rows = db.execute(
        "SELECT operation_id, entity_id, operation_type, payload_hash, sequence, "
        "state, attempts, next_attempt_at, created_at, acknowledged_at "
        "FROM sync_outbox ORDER BY sequence"
    ).fetchall()
    digest = hashlib.sha256()
    for row in rows:
        encoded = repr(row).encode("utf-8")
        digest.update(len(encoded).to_bytes(8, "big"))
        digest.update(encoded)
    return len(rows), digest.hexdigest()


def inspect(db):
    integrity = db.execute("PRAGMA integrity_check").fetchone()[0]
    fk_violations = len(db.execute("PRAGMA foreign_key_check").fetchall())
    counts = {}
    for table in tables(db):
        safe = '"' + table.replace('"', '""') + '"'
        counts[table] = db.execute(f"SELECT COUNT(*) FROM {safe}").fetchone()[0]
    outbox_states = dict(
        db.execute("SELECT state, COUNT(*) FROM sync_outbox GROUP BY state")
    )
    return integrity, fk_violations, counts, outbox_states


def main():
    if len(sys.argv) != 4:
        raise SystemExit("usage: verify_users_admin_upgrade.py <v9-backup> <v10-db> <report.json>")
    before_path, after_path, report_path = map(Path, sys.argv[1:])
    with open_readonly(before_path) as before, open_readonly(after_path) as after:
        before_version = before.execute("PRAGMA user_version").fetchone()[0]
        after_version = after.execute("PRAGMA user_version").fetchone()[0]
        if (before_version, after_version) != (9, 10):
            raise SystemExit(f"Expected schema 9 -> 10, got {before_version} -> {after_version}.")
        before_tables, after_tables = tables(before), tables(after)
        if before_tables != after_tables:
            raise SystemExit("Table set changed during the add-column migration.")

        table_results = {}
        for table in before_tables:
            old_columns = columns(before, table)
            new_columns = columns(after, table)
            if not set(old_columns).issubset(new_columns):
                raise SystemExit(f"Existing columns disappeared from {table}.")
            before_count, before_hash = table_digest(before, table, old_columns)
            after_count, after_hash = table_digest(after, table, old_columns)
            if (before_count, before_hash) != (after_count, after_hash):
                raise SystemExit(f"Existing rows changed in table {table}.")
            table_results[table] = {"count": after_count, "existing_columns_unchanged": True}

        new_account_columns = {"phone", "must_change_password", "last_sign_in_at"}
        if not new_account_columns.issubset(columns(after, "local_staff_accounts")):
            raise SystemExit("Expected v10 account columns are missing.")
        default_mismatches = after.execute(
            "SELECT COUNT(*) FROM local_staff_accounts "
            "WHERE phone IS NOT NULL OR must_change_password != 0 "
            "OR last_sign_in_at IS NOT NULL"
        ).fetchone()[0]
        if default_mismatches:
            raise SystemExit("Unexpected account values appeared during migration.")

        before_outbox, after_outbox = outbox_digest(before), outbox_digest(after)
        if before_outbox != after_outbox:
            raise SystemExit("Outbox operations changed during migration.")
        integrity, fk_violations, counts, states = inspect(after)
        if integrity != "ok" or fk_violations:
            raise SystemExit("SQLite integrity or foreign-key verification failed.")

        financial_totals = {}
        for table in ("payments", "refunds"):
            if table in after_tables and "amount_minor" in columns(after, table):
                financial_totals[table] = after.execute(
                    f"SELECT COALESCE(SUM(amount_minor), 0) FROM {table}"
                ).fetchone()[0]

        report = {
            "schema_before": before_version,
            "schema_after": after_version,
            "integrity": integrity,
            "foreign_key_violations": fk_violations,
            "table_results": table_results,
            "financial_totals_minor": financial_totals,
            "outbox_count": after_outbox[0],
            "outbox_sha256": after_outbox[1],
            "outbox_states": states,
            "tables_compared": len(table_results),
            "existing_rows_and_outbox_unchanged": True,
        }
        report_path.parent.mkdir(parents=True, exist_ok=True)
        report_path.write_text(json.dumps(report, indent=2), encoding="utf-8")
        print(
            json.dumps(
                {
                    "schema_before": before_version,
                    "schema_after": after_version,
                    "integrity": integrity,
                    "foreign_key_violations": fk_violations,
                    "tables_compared": len(table_results),
                    "accounts": counts.get("local_staff_accounts", 0),
                    "members": counts.get("members", 0),
                    "outbox_count": after_outbox[0],
                    "outbox_states": states,
                    "existing_rows_and_outbox_unchanged": True,
                },
                indent=2,
            )
        )


if __name__ == "__main__":
    main()
