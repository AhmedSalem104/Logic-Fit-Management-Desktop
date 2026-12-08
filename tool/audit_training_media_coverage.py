"""Read-only coverage and provenance audit for the installed training catalog."""

import argparse
import hashlib
import json
import pathlib
import sqlite3
from collections import Counter


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--db", required=True)
    parser.add_argument("--verify-hashes", action="store_true")
    args = parser.parse_args()
    db_path = pathlib.Path(args.db).resolve()
    db = sqlite3.connect(f"file:{db_path.as_posix()}?mode=ro", uri=True)
    db.row_factory = sqlite3.Row
    errors = []

    totals = {}
    for kind, table, link_table, owner_field in [
        ("muscles", "training_muscles", "training_muscle_media", "muscle_id"),
        ("exercises", "training_exercises", "training_exercise_media", "exercise_id"),
        ("foods", "training_foods", "training_food_media", "food_id"),
    ]:
        total = db.execute(f"SELECT COUNT(*) FROM {table}").fetchone()[0]
        linked = db.execute(
            f"SELECT COUNT(DISTINCT {owner_field}) FROM {link_table}"
        ).fetchone()[0]
        uncovered = db.execute(
            f"SELECT id FROM {table} WHERE id NOT IN (SELECT {owner_field} FROM {link_table})"
        ).fetchall()
        reasons = 0
        for row in uncovered:
            note = db.execute(
                "SELECT 1 FROM training_media_curation_notes WHERE catalog_kind=? AND owner_id=?",
                (kind, row[0]),
            ).fetchone()
            reasons += int(note is not None)
            if note is None:
                errors.append(f"{kind} record without image or explanation: {row[0]}")
        totals[kind] = {
            "records": total,
            "with_images": linked,
            "without_images": len(uncovered),
            "unpictured_with_explanation": reasons,
            "coverage_percent": round(linked * 100 / total, 2) if total else 100,
        }

    exercises = db.execute("""
      SELECT exercise_id,
        SUM(CASE WHEN role='start' THEN 1 ELSE 0 END) AS starts,
        SUM(CASE WHEN role='end' THEN 1 ELSE 0 END) AS ends,
        SUM(CASE WHEN role='gallery' THEN 1 ELSE 0 END) AS gallery
      FROM training_exercise_media GROUP BY exercise_id
    """).fetchall()
    full_rom = sum(row["starts"] == 1 and row["ends"] == 1 for row in exercises)
    static = sum(row["gallery"] >= 1 and row["starts"] == 0 and row["ends"] == 0 for row in exercises)
    invalid_rom = [row["exercise_id"] for row in exercises if not (
        (row["starts"] == 1 and row["ends"] == 1) or
        (row["gallery"] >= 1 and row["starts"] == 0 and row["ends"] == 0)
    )]
    for exercise_id in invalid_rom:
        errors.append(f"exercise has an incomplete start/end pair: {exercise_id}")
    for row in exercises:
        if row["gallery"] and row["starts"] == 0 and row["ends"] == 0:
            if db.execute(
                "SELECT 1 FROM training_media_curation_notes WHERE catalog_kind='exercises' AND owner_id=?",
                (row["exercise_id"],),
            ).fetchone() is None:
                errors.append(f"static pose lacks explanation: {row['exercise_id']}")

    identical_sequences = db.execute("""
      SELECT s.exercise_id FROM training_exercise_media s
      JOIN training_exercise_media e ON e.exercise_id=s.exercise_id
      WHERE s.role='start' AND e.role='end' AND s.media_file_id=e.media_file_id
    """).fetchall()
    if identical_sequences:
        errors.extend(
            f"start/end point to the same image: {row['exercise_id']}"
            for row in identical_sequences
        )

    identical_original_art = db.execute("""
      SELECT s.exercise_id FROM training_exercise_media s
      JOIN training_exercise_media e ON e.exercise_id=s.exercise_id
      JOIN training_media_files sf ON sf.id=s.media_file_id
      JOIN training_media_files ef ON ef.id=e.media_file_id
      JOIN training_media_curation_notes n
        ON n.catalog_kind='exercises' AND n.owner_id=s.exercise_id
      WHERE s.role='start' AND e.role='end'
        AND n.reason_code IN ('original_vector_movement_guide','original_isometric_setup_and_hold')
        AND sf.sha256=ef.sha256
    """).fetchall()
    if identical_original_art:
        errors.extend(
            f"original start/end artwork is byte-identical: {row['exercise_id']}"
            for row in identical_original_art
        )
    isometric_setup_hold = db.execute("""
      SELECT COUNT(*) FROM training_media_curation_notes
      WHERE catalog_kind='exercises' AND reason_code='original_isometric_setup_and_hold'
    """).fetchone()[0]

    image_rows = db.execute("SELECT id,path,sha256 FROM training_media_files").fetchall()
    bad_paths = []
    bad_hashes = []
    for row in image_rows:
        path = pathlib.Path(row["path"])
        if not path.is_file():
            bad_paths.append(row["id"])
        elif args.verify_hashes and hashlib.sha256(path.read_bytes()).hexdigest() != row["sha256"]:
            bad_hashes.append(row["id"])
    if bad_paths:
        errors.extend(f"missing media file: {item}" for item in bad_paths)
    if bad_hashes:
        errors.extend(f"image hash mismatch: {item}" for item in bad_hashes)

    provenance = db.execute("SELECT source_name,license_name FROM training_media_provenance").fetchall()
    provenance_sources = Counter(row["source_name"] for row in provenance)
    licenses = Counter(row["license_name"] for row in provenance)
    missing_provenance = db.execute("""
      SELECT COUNT(*) FROM training_media_files f
      LEFT JOIN training_media_provenance p ON p.media_file_id=f.id
      WHERE p.media_file_id IS NULL
    """).fetchone()[0]
    if missing_provenance:
        errors.append(f"{missing_provenance} image records lack source/license provenance")
    empty_provenance = db.execute("""
      SELECT COUNT(*) FROM training_media_provenance
      WHERE TRIM(source_name)='' OR TRIM(license_name)=''
    """).fetchone()[0]
    if empty_provenance:
        errors.append(f"{empty_provenance} provenance records lack a source or license name")

    incomplete_notes = db.execute("""
      SELECT COUNT(*) FROM training_media_curation_notes
      WHERE TRIM(reason_text_ar)='' OR TRIM(reason_text_en)=''
    """).fetchone()[0]
    if incomplete_notes:
        errors.append(f"{incomplete_notes} curation notes lack Arabic or English explanations")

    reason_counts = {
        row["catalog_kind"] + ":" + row["reason_code"]: row["total"]
        for row in db.execute("""
          SELECT catalog_kind,reason_code,COUNT(*) AS total
          FROM training_media_curation_notes GROUP BY catalog_kind,reason_code
        """)
    }
    integrity = db.execute("PRAGMA integrity_check").fetchone()[0]
    foreign_keys = db.execute("PRAGMA foreign_key_check").fetchall()
    if integrity != "ok":
        errors.append("SQLite integrity_check did not return ok")
    if foreign_keys:
        errors.append(f"SQLite foreign_key_check returned {len(foreign_keys)} rows")
    outbox = db.execute("SELECT state,COUNT(*) AS total FROM sync_outbox GROUP BY state").fetchall()

    report = {
        "db_version": db.execute("PRAGMA user_version").fetchone()[0],
        "catalogs": totals,
        "exercise_start_end_pairs": full_rom,
        "identical_start_end_pairs": len(identical_sequences),
        "single_pose_static_exercises": static,
        "original_isometric_setup_hold_pairs": isometric_setup_hold,
        "byte_identical_original_start_end_pairs": len(identical_original_art),
        "exercise_link_records": len(exercises),
        "unique_images": len(image_rows),
        "image_files_missing": len(bad_paths),
        "image_hash_mismatches": len(bad_hashes),
        "provenance_rows": len(provenance),
        "missing_provenance": missing_provenance,
        "empty_provenance": empty_provenance,
        "incomplete_curation_notes": incomplete_notes,
        "source_counts": dict(provenance_sources),
        "license_counts": dict(licenses),
        "curation_notes": reason_counts,
        "outbox_states": {row["state"]: row["total"] for row in outbox},
        "sqlite_integrity": integrity,
        "foreign_key_issues": len(foreign_keys),
        "errors": errors,
    }
    print(json.dumps(report, ensure_ascii=False, indent=2))
    db.close()
    if errors:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
