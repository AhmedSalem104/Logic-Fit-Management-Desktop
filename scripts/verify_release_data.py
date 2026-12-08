"""Create and compare consistent, read-only SQLite release snapshots.

Reports contain aggregate counts and hashes only, never member details.
"""

import hashlib
import json
import sqlite3
import sys
from pathlib import Path


def inspect(path):
    with sqlite3.connect(path.resolve().as_uri() + '?mode=ro', uri=True) as db:
        tables = [row[0] for row in db.execute(
            "SELECT name FROM sqlite_master WHERE type='table' "
            "AND name NOT LIKE 'sqlite_%' ORDER BY name"
        )]
        fingerprints = {}
        for table in tables:
            safe_name = '"' + table.replace('"', '""') + '"'
            rows = db.execute(f'SELECT * FROM {safe_name}').fetchall()
            serialized = sorted(repr(row).encode('utf-8') for row in rows)
            digest = hashlib.sha256()
            for row in serialized:
                digest.update(len(row).to_bytes(8, 'big'))
                digest.update(row)
            fingerprints[table] = {'count': len(rows), 'sha256': digest.hexdigest()}
        states = dict(db.execute(
            'SELECT state, COUNT(*) FROM sync_outbox GROUP BY state'
        ))
        return {
            'integrity': db.execute('PRAGMA integrity_check').fetchone()[0],
            'foreign_key_violations': len(db.execute('PRAGMA foreign_key_check').fetchall()),
            'schema_version': db.execute('PRAGMA user_version').fetchone()[0],
            'outbox_states': states,
            'tables': fingerprints,
        }


def main():
    mode, source_arg, target_arg, report_arg = sys.argv[1:]
    source, target, report = map(Path, (source_arg, target_arg, report_arg))
    if mode == 'backup':
        if target.exists():
            raise SystemExit('Refusing to overwrite an existing backup.')
        target.parent.mkdir(parents=True, exist_ok=True)
        with sqlite3.connect(source.resolve().as_uri() + '?mode=ro', uri=True) as src:
            with sqlite3.connect(target) as dst:
                src.backup(dst)
    elif mode != 'compare':
        raise SystemExit('Unknown mode.')
    first, second = inspect(source), inspect(target)
    if first != second:
        differences = [name for name in first['tables'].keys() | second['tables'].keys()
                       if first['tables'].get(name) != second['tables'].get(name)]
        raise SystemExit('Snapshot mismatch: ' + ', '.join(sorted(differences)))
    if first['integrity'] != 'ok' or first['foreign_key_violations']:
        raise SystemExit('SQLite integrity or foreign-key check failed.')
    report.parent.mkdir(parents=True, exist_ok=True)
    report.write_text(json.dumps(first, indent=2), encoding='utf-8')
    print(json.dumps({
        'integrity': first['integrity'],
        'foreign_key_violations': first['foreign_key_violations'],
        'schema_version': first['schema_version'],
        'member_count': first['tables']['members']['count'],
        'staff_count': first['tables']['local_staff_accounts']['count'],
        'outbox_states': first['outbox_states'],
        'tables_compared': len(first['tables']),
        'all_rows_match': True,
    }, indent=2))


if __name__ == '__main__':
    main()
