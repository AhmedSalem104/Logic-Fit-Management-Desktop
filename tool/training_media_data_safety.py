"""Back up and compare Logic Fit SQLite data around training-media import.

The report contains table counts and hashes only; it never prints member data.
"""

import argparse
import hashlib
import json
import pathlib
import sqlite3
from datetime import datetime


MEDIA_TABLES = {
    "training_media_files",
    "training_media_provenance",
    "training_media_curation_notes",
    "training_muscle_media",
    "training_exercise_media",
    "training_food_media",
}


def _value(value):
    if isinstance(value, bytes):
        return {"blob_sha256": hashlib.sha256(value).hexdigest(), "length": len(value)}
    return value


def _table_hash(connection, table):
    escaped = table.replace('"', '""')
    pk = [
        row[1]
        for row in sorted(
            (row for row in connection.execute(f'PRAGMA table_info("{escaped}")') if row[5]),
            key=lambda row: row[5],
        )
    ]
    order = " ORDER BY " + ",".join(f'"{name.replace(chr(34), chr(34)*2)}"' for name in pk) if pk else ""
    digest = hashlib.sha256()
    hashes = []
    count = 0
    for row in connection.execute(f'SELECT * FROM "{escaped}"{order}'):
        encoded = json.dumps([_value(value) for value in row], ensure_ascii=False, separators=(",", ":"))
        row_hash = hashlib.sha256(encoded.encode("utf-8")).hexdigest()
        hashes.append(row_hash)
        digest.update(encoded.encode("utf-8"))
        digest.update(b"\n")
        count += 1
    return count, digest.hexdigest(), hashes


def _snapshot(path):
    connection = sqlite3.connect(f"file:{pathlib.Path(path).resolve().as_posix()}?mode=ro", uri=True)
    connection.row_factory = sqlite3.Row
    tables = sorted(
        row[0]
        for row in connection.execute("SELECT name FROM sqlite_master WHERE type='table'")
        if not row[0].startswith("sqlite_")
    )
    table_hashes = {}
    counts = {}
    audit_hashes = []
    minor_totals = {}
    for table in tables:
        count, digest, hashes = _table_hash(connection, table)
        counts[table] = count
        table_hashes[table] = digest
        if table == "audit_logs":
            audit_hashes = hashes
        escaped = table.replace('"', '""')
        for column in connection.execute(f'PRAGMA table_info("{escaped}")'):
            name = column[1]
            if name.endswith("_minor"):
                key = f"{table}.{name}"
                minor_totals[key] = connection.execute(
                    f'SELECT COALESCE(SUM("{name.replace(chr(34), chr(34)*2)}"),0) FROM "{escaped}"'
                ).fetchone()[0]
    outbox = []
    if "sync_outbox" in tables:
        outbox = [
            list(row)
            for row in connection.execute("""
              SELECT operation_id,entity_id,operation_type,payload_version,payload_json,payload_hash,
                     sequence,state,attempts,next_attempt_at,created_at,acknowledged_at
              FROM sync_outbox ORDER BY sequence
            """)
        ]
    result = {
        "schema_version": connection.execute("PRAGMA user_version").fetchone()[0],
        "integrity": connection.execute("PRAGMA integrity_check").fetchone()[0],
        "foreign_key_errors": len(connection.execute("PRAGMA foreign_key_check").fetchall()),
        "tables": tables,
        "table_counts": counts,
        "table_hashes": table_hashes,
        "audit_row_hashes": audit_hashes,
        "media_owner_counts": {
            "muscles": connection.execute("SELECT COUNT(DISTINCT muscle_id) FROM training_muscle_media").fetchone()[0]
            if "training_muscle_media" in tables else 0,
            "exercises": connection.execute("SELECT COUNT(DISTINCT exercise_id) FROM training_exercise_media").fetchone()[0]
            if "training_exercise_media" in tables else 0,
            "foods": connection.execute("SELECT COUNT(DISTINCT food_id) FROM training_food_media").fetchone()[0]
            if "training_food_media" in tables else 0,
        },
        "minor_totals": minor_totals,
        "outbox_digest": hashlib.sha256(
            "\n".join(json.dumps(row, ensure_ascii=False, separators=(",", ":")) for row in outbox).encode("utf-8")
        ).hexdigest(),
        "outbox_rows": len(outbox),
        "outbox_pending": connection.execute(
            "SELECT COUNT(*) FROM sync_outbox WHERE state='pending'"
        ).fetchone()[0]
        if "sync_outbox" in tables else 0,
    }
    connection.close()
    return result


def backup(source, directory):
    source = pathlib.Path(source).resolve()
    target_dir = pathlib.Path(directory).resolve()
    target_dir.mkdir(parents=True, exist_ok=True)
    before = _snapshot(source)
    if before["integrity"] != "ok" or before["foreign_key_errors"]:
        raise RuntimeError("The live database failed integrity checks before backup.")
    stamp = datetime.now().strftime("%Y%m%d-%H%M%S")
    target = target_dir / f"top_gym_alpha.before_training_media_v17_{stamp}.sqlite"
    if target.exists():
        raise RuntimeError("Refusing to overwrite an existing database backup.")
    src = sqlite3.connect(f"file:{source.as_posix()}?mode=ro", uri=True)
    dst = sqlite3.connect(target)
    try:
        src.backup(dst)
    finally:
        dst.close()
        src.close()
    after_copy = _snapshot(target)
    for key in ("schema_version", "integrity", "foreign_key_errors", "table_counts", "table_hashes", "minor_totals", "outbox_digest", "outbox_rows", "outbox_pending"):
        if after_copy[key] != before[key]:
            target.unlink(missing_ok=True)
            raise RuntimeError(f"Backup verification mismatch in {key}.")
    baseline_path = pathlib.Path(f"{target}.baseline.json")
    baseline_path.write_text(json.dumps(before, ensure_ascii=False, indent=2), encoding="utf-8")
    print(json.dumps({
        "status": "BACKUP_VERIFIED",
        "backup_path": str(target),
        "baseline_path": str(baseline_path),
        "backup_sha256": hashlib.sha256(target.read_bytes()).hexdigest(),
        "schema_version": before["schema_version"],
        "sqlite_integrity": before["integrity"],
        "foreign_key_errors": before["foreign_key_errors"],
        "table_counts": before["table_counts"],
        "minor_totals": before["minor_totals"],
        "outbox_rows": before["outbox_rows"],
        "outbox_pending": before["outbox_pending"],
        "outbox_digest": before["outbox_digest"],
    }, ensure_ascii=False, indent=2))


def verify(after_path, baseline_path):
    before = json.loads(pathlib.Path(baseline_path).read_text(encoding="utf-8"))
    after = _snapshot(after_path)
    errors = []
    if after["schema_version"] != 17:
        errors.append(f"expected schema 17, got {after['schema_version']}")
    if after["integrity"] != "ok":
        errors.append("SQLite integrity_check failed")
    if after["foreign_key_errors"]:
        errors.append(f"foreign_key_check returned {after['foreign_key_errors']} rows")
    old_tables = set(before["tables"])
    if not MEDIA_TABLES.issubset(after["tables"]):
        errors.append("one or more training-media tables are missing")
    for table in old_tables - {"audit_logs"} - MEDIA_TABLES:
        if table not in after["table_counts"]:
            errors.append(f"existing table disappeared: {table}")
        elif before["table_counts"][table] != after["table_counts"][table] or before["table_hashes"][table] != after["table_hashes"][table]:
            errors.append(f"existing table changed: {table}")
    expected_media_rows = max(
        0,
        after["table_counts"].get("training_media_files", 0)
        - before["table_counts"].get("training_media_files", 0),
    )
    current_owner_counts = after["media_owner_counts"]
    prior_owner_counts = before.get("media_owner_counts", {"muscles": 0, "exercises": 0, "foods": 0})
    new_catalog_links = sum(
        max(0, current_owner_counts[kind] - prior_owner_counts.get(kind, 0))
        for kind in ("muscles", "exercises", "foods")
    )
    if "audit_logs" in old_tables:
        current_audit_hashes = set(after["audit_row_hashes"])
        missing_audit = sum(item not in current_audit_hashes for item in before["audit_row_hashes"])
        if missing_audit:
            errors.append(f"{missing_audit} existing audit rows changed or disappeared")
        if after["table_counts"]["audit_logs"] != before["table_counts"]["audit_logs"] + expected_media_rows + new_catalog_links:
            errors.append("media import audit rows do not match new images and linked catalog records")
    if before["minor_totals"] != after["minor_totals"]:
        errors.append("financial integer-minor-unit totals changed")
    if before["outbox_digest"] != after["outbox_digest"]:
        errors.append("sync outbox rows changed")
    if before["outbox_rows"] != after["outbox_rows"] or before["outbox_pending"] != after["outbox_pending"]:
        errors.append("sync outbox counts changed")
    result = {
        "status": "PASS" if not errors else "FAIL",
        "errors": errors,
        "schema_before_after": [before["schema_version"], after["schema_version"]],
        "existing_non_audit_tables_unchanged": not any("existing table changed" in error for error in errors),
        "existing_audit_rows_preserved": not any("audit rows" in error for error in errors),
        "audit_rows_before_after": [before["table_counts"].get("audit_logs"), after["table_counts"].get("audit_logs")],
        "new_media_file_rows": expected_media_rows,
        "new_catalog_owner_links": new_catalog_links,
        "financial_minor_totals_unchanged": before["minor_totals"] == after["minor_totals"],
        "outbox_rows_pending_digest_unchanged": before["outbox_digest"] == after["outbox_digest"],
        "outbox_rows": after["outbox_rows"],
        "outbox_pending": after["outbox_pending"],
        "sqlite_integrity": after["integrity"],
        "foreign_key_errors": after["foreign_key_errors"],
    }
    print(json.dumps(result, ensure_ascii=False, indent=2))
    if errors:
        raise SystemExit(1)


def main():
    parser = argparse.ArgumentParser()
    subparsers = parser.add_subparsers(dest="action", required=True)
    backup_parser = subparsers.add_parser("backup")
    backup_parser.add_argument("--db", required=True)
    backup_parser.add_argument("--directory", required=True)
    verify_parser = subparsers.add_parser("verify")
    verify_parser.add_argument("--db", required=True)
    verify_parser.add_argument("--baseline", required=True)
    args = parser.parse_args()
    if args.action == "backup":
        backup(args.db, args.directory)
    else:
        verify(args.db, args.baseline)


if __name__ == "__main__":
    main()
