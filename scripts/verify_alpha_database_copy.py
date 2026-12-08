"""Compare SQLite integrity and core row totals between an Alpha DB and copy."""

from __future__ import annotations

import json
import sqlite3
import sys
from pathlib import Path


TABLES = (
    "members",
    "subscriptions",
    "payments",
    "refunds",
    "financial_adjustments",
    "attendance_visits",
    "local_staff_accounts",
    "audit_logs",
    "sync_outbox",
)


def inspect(path: Path) -> dict[str, object]:
    connection = sqlite3.connect(f"file:{path.as_posix()}?mode=ro", uri=True)
    try:
        existing = {
            row[0]
            for row in connection.execute(
                "SELECT name FROM sqlite_master WHERE type='table'"
            )
        }
        counts = {
            table: connection.execute(f'SELECT COUNT(*) FROM "{table}"').fetchone()[0]
            for table in TABLES
            if table in existing
        }
        sums = {}
        for table, column in (
            ("subscriptions", "final_price_minor"),
            ("payments", "amount_minor"),
            ("refunds", "amount_minor"),
            ("financial_adjustments", "amount_minor"),
        ):
            if table in existing:
                columns = {
                    row[1]
                    for row in connection.execute(f'PRAGMA table_info("{table}")')
                }
                if column in columns:
                    sums[f"{table}.{column}"] = connection.execute(
                        f'SELECT COALESCE(SUM("{column}"), 0) FROM "{table}"'
                    ).fetchone()[0]
        return {
            "integrity": connection.execute("PRAGMA integrity_check").fetchone()[0],
            "foreign_key_violations": len(
                connection.execute("PRAGMA foreign_key_check").fetchall()
            ),
            "counts": counts,
            "financial_sums_minor": sums,
        }
    finally:
        connection.close()


def main() -> int:
    source, copied = (Path(value) for value in sys.argv[1:3])
    source_report = inspect(source)
    copy_report = inspect(copied)
    print(json.dumps({"source": source_report, "copy": copy_report}, indent=2))
    if source_report != copy_report:
        print("Database copy differs from source.", file=sys.stderr)
        return 1
    if source_report["integrity"] != "ok" or source_report["foreign_key_violations"]:
        print("Database integrity check failed.", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
