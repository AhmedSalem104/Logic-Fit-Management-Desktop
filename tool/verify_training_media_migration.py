"""Test the v16-to-v17 media migration/import on a disposable DB copy."""

import argparse
import hashlib
import json
import os
import pathlib
import shutil
import sqlite3
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[1]


def snapshot(path):
    db = sqlite3.connect(f"file:{pathlib.Path(path).resolve().as_posix()}?mode=ro", uri=True)
    db.row_factory = sqlite3.Row
    tables = {row[0] for row in db.execute("SELECT name FROM sqlite_master WHERE type='table'")}
    business = [
        "members", "subscriptions", "payments", "refunds", "financial_adjustments",
        "membership_freezes", "attendance_visits", "local_staff_accounts",
        "user_branch_assignments", "user_permission_overrides", "training_muscles",
        "training_exercises", "training_foods", "sync_outbox",
    ]
    counts = {table: db.execute(f"SELECT COUNT(*) FROM {table}").fetchone()[0] for table in business if table in tables}
    totals = {}
    for table, column in [("payments", "amount_minor"), ("refunds", "amount_minor"), ("financial_adjustments", "amount_minor")]:
        if table in tables:
            totals[table] = db.execute(f"SELECT COALESCE(SUM({column}),0) FROM {table}").fetchone()[0]
    outbox_rows = db.execute("""
      SELECT operation_id,entity_id,operation_type,payload_version,payload_json,payload_hash,
             sequence,state,attempts,next_attempt_at,created_at,acknowledged_at
      FROM sync_outbox ORDER BY sequence
    """).fetchall()
    canonical = "\n".join(json.dumps(list(row), separators=(",", ":")) for row in outbox_rows)
    result = {
        "version": db.execute("PRAGMA user_version").fetchone()[0],
        "integrity": db.execute("PRAGMA integrity_check").fetchone()[0],
        "foreign_key_errors": len(db.execute("PRAGMA foreign_key_check").fetchall()),
        "business_counts": counts,
        "media_counts": {
            table: db.execute(f"SELECT COUNT(*) FROM {table}").fetchone()[0]
            for table in (
                "training_media_files", "training_media_provenance", "training_muscle_media",
                "training_exercise_media", "training_food_media", "training_media_curation_notes",
            ) if table in tables
        },
        "financial_totals": totals,
        "audit_rows": db.execute("SELECT COUNT(*) FROM audit_logs").fetchone()[0]
        if "audit_logs" in tables else 0,
        "outbox_rows": len(outbox_rows),
        "outbox_pending": db.execute("SELECT COUNT(*) FROM sync_outbox WHERE state='pending'").fetchone()[0],
        "outbox_digest": hashlib.sha256(canonical.encode("utf-8")).hexdigest(),
        "tables": tables,
    }
    db.close()
    return result


def backup_copy(source, target):
    source_db = sqlite3.connect(f"file:{pathlib.Path(source).resolve().as_posix()}?mode=ro", uri=True)
    target_db = sqlite3.connect(target)
    try:
        source_db.backup(target_db)
    finally:
        target_db.close()
        source_db.close()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--db", required=True)
    parser.add_argument("--manifest", required=True)
    parser.add_argument("--flutter", default=r"C:\dev\flutter\bin\flutter.bat")
    args = parser.parse_args()
    live = pathlib.Path(args.db).resolve()
    manifest_path = pathlib.Path(args.manifest).resolve()
    before = snapshot(live)
    if before["version"] != 16 or before["integrity"] != "ok" or before["foreign_key_errors"]:
        raise RuntimeError("Expected a valid schema-v16 database before migration testing.")

    complete = json.loads(manifest_path.read_text(encoding="utf-8"))
    selected = []
    for kind in ("muscles", "exercises", "foods"):
        candidates = [entry for entry in complete["entries"] if entry["kind"] == kind]
        if kind == "exercises":
            candidates = [entry for entry in candidates if {link["role"] for link in entry["links"]} >= {"start", "end"}]
        selected.append(candidates[0])
    asset_keys = {link["asset_key"] for entry in selected for link in entry["links"]}
    first_owner_ids = {(entry["kind"], entry["owner_id"]) for entry in selected}
    gap = next(
        note for note in complete["gaps"]
        if (note["kind"], note["owner_id"]) not in first_owner_ids
    )
    fixture = {
        "assets": {key: complete["assets"][key] for key in asset_keys},
        "entries": selected,
        "gaps": [gap],
    }

    with tempfile.TemporaryDirectory(prefix="logicfit-media-migration-test-") as temp:
        temp_root = pathlib.Path(temp)
        copy_path = temp_root / "alpha-v16-copy.sqlite"
        fixture_path = temp_root / "fixture-manifest.json"
        image_root = temp_root / "training-images"
        fixture_path.write_text(json.dumps(fixture, ensure_ascii=False), encoding="utf-8")
        backup_copy(live, copy_path)
        copied = snapshot(copy_path)
        if copied["outbox_digest"] != before["outbox_digest"]:
            raise RuntimeError("Disposable DB copy does not match the source outbox.")

        env = os.environ.copy()
        env["LOGIC_FIT_MEDIA_IMPORT_DB"] = str(copy_path)
        env["LOGIC_FIT_MEDIA_IMPORT_MANIFEST"] = str(fixture_path)
        env["LOGIC_FIT_MEDIA_IMPORT_IMAGE_ROOT"] = str(image_root)
        command = f'"{args.flutter}" test --no-pub test/training_media_import_integration_test.dart'
        first = subprocess.run(command, cwd=ROOT, env=env, shell=True, text=True, capture_output=True)
        if first.returncode:
            raise RuntimeError(f"First import failed: {first.stderr}\n{first.stdout}")
        once = snapshot(copy_path)
        second = subprocess.run(command, cwd=ROOT, env=env, shell=True, text=True, capture_output=True)
        if second.returncode:
            raise RuntimeError(f"Repeat import failed: {second.stderr}\n{second.stdout}")
        twice = snapshot(copy_path)

        expected_tables = {
            "training_media_provenance", "training_media_curation_notes",
            "training_media_files", "training_muscle_media", "training_exercise_media", "training_food_media",
        }
        if once["version"] != 17 or once["integrity"] != "ok" or once["foreign_key_errors"]:
            raise RuntimeError("The disposable database failed schema-v17 integrity checks.")
        if not expected_tables.issubset(once["tables"]):
            raise RuntimeError("The migration did not create all media/provenance tables.")
        if once["business_counts"] != before["business_counts"]:
            raise RuntimeError("Business record counts changed during the test import.")
        if once["financial_totals"] != before["financial_totals"]:
            raise RuntimeError("Financial totals changed during the test import.")
        if once["outbox_digest"] != before["outbox_digest"]:
            raise RuntimeError("The outbox changed during the test import.")
        if once["outbox_rows"] != before["outbox_rows"] or once["outbox_pending"] != before["outbox_pending"]:
            raise RuntimeError("The outbox counts changed during the test import.")
        for table in ("training_media_files", "training_media_provenance", "training_muscle_media", "training_exercise_media", "training_food_media", "training_media_curation_notes"):
            if once.get("tables") and table not in once["tables"]:
                raise RuntimeError(f"Missing expected migrated table: {table}")
        media_counts_once = once["media_counts"]
        media_counts_twice = twice["media_counts"]
        if once["outbox_digest"] != twice["outbox_digest"] or once["business_counts"] != twice["business_counts"]:
            raise RuntimeError("A repeated import changed core records or outbox data.")
        if media_counts_once != media_counts_twice:
            raise RuntimeError("A repeated import duplicated library rows.")
        if once["audit_rows"] != twice["audit_rows"]:
            raise RuntimeError("A repeated import generated duplicate audit rows.")

        result = {
            "status": "PASS",
            "schema_before": before["version"],
            "schema_after": once["version"],
            "business_rows_preserved": once["business_counts"] == before["business_counts"],
            "financial_totals_preserved": once["financial_totals"] == before["financial_totals"],
            "outbox_digest_preserved": once["outbox_digest"] == before["outbox_digest"],
            "outbox_rows_before_after": [before["outbox_rows"], once["outbox_rows"]],
            "pending_before_after": [before["outbox_pending"], once["outbox_pending"]],
            "idempotent_repeat": True,
            "audit_rows_after_first_second_import": [once["audit_rows"], twice["audit_rows"]],
            "integrity": once["integrity"],
            "foreign_key_errors": once["foreign_key_errors"],
            "test_import_first_result": first.stdout.strip(),
            "test_import_second_result": second.stdout.strip(),
        }
        print(json.dumps(result, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
