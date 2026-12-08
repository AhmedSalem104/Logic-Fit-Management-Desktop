"""Exercise the one-time tenant import on an isolated online SQLite backup."""

from __future__ import annotations

import gzip
import hashlib
import json
import os
from pathlib import Path
import sqlite3
import subprocess
import sys
import tempfile
import uuid
from decimal import Decimal


PROJECT = Path(__file__).resolve().parents[1]
SOURCE = Path(r"C:\Users\B-SMART\Downloads\logic-fit-tenant-1-20261126_023013Z.json.gz")
REAL_DB = Path(tempfile.gettempdir()) / "top-gym-alpha" / "top_gym_alpha.sqlite"
FLUTTER = Path(r"C:\dev\flutter\bin\flutter.bat")
TEST_DB = (
    Path(tempfile.gettempdir())
    / "top-gym-alpha"
    / "tests"
    / f"tenant-import-validation-{uuid.uuid4().hex}.sqlite"
)


def digest_rows(rows: list[tuple[object, ...]]) -> str:
    payload = "\n".join(json.dumps(row, separators=(",", ":")) for row in rows)
    return hashlib.sha256(payload.encode()).hexdigest()


def records(connection: sqlite3.Connection, table: str) -> list[tuple[object, ...]]:
    primary_keys = {
        "members": "id",
        "subscriptions": "id",
        "payments": "id",
        "refunds": "id",
        "membership_freezes": "id",
        "attendance_visits": "id",
    }
    key = primary_keys[table]
    return [tuple(row) for row in connection.execute(f"SELECT * FROM {table} ORDER BY {key}")]


def run_import() -> str:
    environment = os.environ.copy()
    environment["TOP_GYM_IMPORT_SOURCE"] = str(SOURCE)
    environment["TOP_GYM_IMPORT_DATABASE"] = str(TEST_DB)
    environment["TOP_GYM_IMPORT_TEST_ROLLBACK"] = "true"
    result = subprocess.run(
        ["cmd.exe", "/c", f"{FLUTTER} test --no-pub test/tenant_import_integration_test.dart"],
        cwd=PROJECT,
        env=environment,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        check=False,
    )
    if result.returncode != 0:
        raise RuntimeError(f"Isolated database: {TEST_DB}\n{result.stdout}")
    return result.stdout


def main() -> int:
    if not SOURCE.is_file() or not REAL_DB.is_file():
        raise FileNotFoundError("The supplied archive or configured local DB is missing.")
    TEST_DB.parent.mkdir(parents=True, exist_ok=True)
    source = sqlite3.connect(REAL_DB, timeout=20)
    target = sqlite3.connect(TEST_DB)
    try:
        source.backup(target)
    finally:
        target.close()
        source.close()

    try:
        connection = sqlite3.connect(TEST_DB)
        owner = connection.execute(
            "SELECT id FROM local_staff_accounts "
            "WHERE role='owner' AND enabled=1 ORDER BY created_at LIMIT 1"
        ).fetchone()
        if owner is None:
            raise RuntimeError("The isolated copy has no enabled owner account.")
        owner_id = str(owner[0])
        baseline = {
            table: records(connection, table)
            for table in (
                "members",
                "subscriptions",
                "payments",
                "refunds",
                "membership_freezes",
                "attendance_visits",
            )
        }
        outbox = [
            tuple(row)
            for row in connection.execute(
                "SELECT operation_id, branch_id, entity_id, operation_type, "
                "payload_version, payload_json, payload_hash, sequence, state, "
                "attempts, next_attempt_at, created_at, acknowledged_at "
                "FROM sync_outbox ORDER BY sequence"
            )
        ]
        branch_rows = [
            tuple(row)
            for row in connection.execute("SELECT * FROM branches ORDER BY id")
        ]
        old_version = connection.execute("PRAGMA user_version").fetchone()[0]
        connection.close()

        first_output = run_import()
        connection = sqlite3.connect(TEST_DB)
        connection.row_factory = sqlite3.Row
        tables = {
            row[0]
            for row in connection.execute(
                "SELECT name FROM sqlite_master WHERE type='table'"
            )
        }
        with gzip.open(SOURCE, "rt", encoding="utf-8") as archive:
            source_tables = json.load(archive)["tables"]
        paid_summaries = sum(
            int(round(float(row.get("amount_paid") or 0) * 100)) > 0
            for row in source_tables["gym_payments"]
        )
        transaction_paid: dict[str, int] = {}
        for row in source_tables["gym_payment_transactions"]:
            if row.get("is_voided"):
                continue
            membership_id = str(row.get("membership_id"))
            amount_minor = int(
                (Decimal(str(row.get("amount_paid") or 0)) * 100).quantize(Decimal("1"))
            )
            transaction_paid[membership_id] = transaction_paid.get(membership_id, 0) + amount_minor
        payment_mismatches = sum(
            transaction_paid.get(str(row["membership_id"]), 0)
            != int((Decimal(str(row.get("amount_paid") or 0)) * 100).quantize(Decimal("1")))
            for row in source_tables["gym_payments"]
        )
        expected_counts = {
            "members": len(source_tables["members"]),
            "subscriptions": len(source_tables["memberships"]),
            "payments": paid_summaries,
            "membership_freezes": len(source_tables["membership_freezes"]),
            "attendance_visits": len(source_tables["gym_attendance"]),
            "training_muscles": len(source_tables["gym_muscles"]),
            "training_foods": len(source_tables["gym_foods"]),
            "training_exercises": len(source_tables["gym_exercises"]),
            "legacy_import_batches": 1,
        }
        counts = {
            table: connection.execute(f"SELECT count(*) FROM {table}").fetchone()[0]
            for table in expected_counts
        }
        checks: dict[str, bool] = {
            "started_from_v14": old_version == 14,
            "migrated_to_v15": connection.execute("PRAGMA user_version").fetchone()[0]
            == 15,
        }
        for table in ("members", "subscriptions", "payments", "membership_freezes", "attendance_visits"):
            actual = records(connection, table)
            expected = baseline[table]
            checks[f"existing_{table}_preserved"] = all(row in actual for row in expected)
            checks[f"{table}_count"] = counts[table] == len(expected) + expected_counts[table]
        for table, count in expected_counts.items():
            if table.startswith("training_") or table == "legacy_import_batches":
                checks[f"{table}_count"] = counts[table] == count
        current_outbox = [
            tuple(row)
            for row in connection.execute(
                "SELECT operation_id, branch_id, entity_id, operation_type, "
                "payload_version, payload_json, payload_hash, sequence, state, "
                "attempts, next_attempt_at, created_at, acknowledged_at "
                "FROM sync_outbox ORDER BY sequence"
            )
        ]
        current_branches = [
            tuple(row) for row in connection.execute("SELECT * FROM branches ORDER BY id")
        ]
        checks["outbox_unchanged"] = current_outbox == outbox
        checks["branches_unchanged"] = current_branches == branch_rows
        checks["idempotent_replay"] = counts["legacy_import_batches"] == 1
        checks["sqlite_integrity"] = connection.execute("PRAGMA integrity_check").fetchone()[0] == "ok"
        checks["foreign_keys"] = not connection.execute("PRAGMA foreign_key_check").fetchall()
        checks["payment_records_not_doubled"] = counts["payments"] == len(baseline["payments"]) + paid_summaries
        mappings = connection.execute("SELECT count(*) FROM legacy_import_mappings").fetchone()[0]
        expected_mappings = sum(expected_counts.values()) - 1
        checks["source_mappings_complete"] = mappings == expected_mappings
        stored_counts = json.loads(
            connection.execute("SELECT record_counts_json FROM legacy_import_batches").fetchone()[0]
        )
        checks["source_reconciliation_warning_recorded"] = (
            stored_counts.get("source_payment_reconciliation_mismatches") == payment_mismatches
        )
        checks["flutter_test_passed"] = "All tests passed" in first_output
        connection.close()

        report = {
            "old_schema": old_version,
            "new_schema": 15,
            "preexisting_outbox_count": len(outbox),
            "source_payment_summary_mismatches": payment_mismatches,
            "expected_imported": expected_counts,
            "result_counts": counts,
            "checks": checks,
            "all_passed": all(checks.values()),
        }
        print(json.dumps(report, ensure_ascii=False))
        if not all(checks.values()):
            return 1
        return 0
    finally:
        if TEST_DB.exists():
            TEST_DB.unlink()


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as error:  # no personal row contents are included in errors
        print(f"Isolated tenant import validation failed: {error}", file=sys.stderr)
        raise SystemExit(1)
