"""Verify an installed database while the user begins legitimate new sessions.

Takes a consistent backup; never modifies the active database. All pre-install
business records and outbox rows must remain identical. Only the outbox sequence
counter may advance; newly created records are counted separately.
"""
import json
import sqlite3
import sys
from pathlib import Path


def readonly(path):
    return sqlite3.connect(Path(path).resolve().as_uri() + '?mode=ro', uri=True)


before_path, active_path, snapshot_path, report_path = sys.argv[1:]
snapshot = Path(snapshot_path)
assert not snapshot.exists(), 'Refusing to overwrite an existing backup'
with readonly(active_path) as active, sqlite3.connect(snapshot) as target:
    active.backup(target)
with readonly(before_path) as before, readonly(snapshot) as after:
    assert after.execute('PRAGMA user_version').fetchone()[0] == 8
    assert after.execute('PRAGMA integrity_check').fetchone()[0] == 'ok'
    assert not after.execute('PRAGMA foreign_key_check').fetchall()
    counts, additions, allowed = {}, {}, []
    for (table,) in before.execute(
            "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'"):
        columns = [r[1] for r in before.execute(f'PRAGMA table_info("{table}")')]
        selection = ','.join('"' + c + '"' for c in columns)
        old = before.execute(f'SELECT {selection} FROM "{table}"').fetchall()
        new = after.execute(f'SELECT {selection} FROM "{table}"').fetchall()
        for row in old:
            if row in new:
                continue
            assert table == 'app_settings' and row[0] == 'outbox_sequence', (
                'Existing record changed in ' + table)
            current = next(r for r in new if r[0] == row[0])
            assert int(current[1]) >= int(row[1])
            allowed.append('outbox_sequence advanced for new user operations')
        counts[table] = {'count': len(new), 'before': len(old)}
        if len(new) != len(old):
            additions[table] = len(new) - len(old)
    assert not after.execute('''SELECT p.id FROM payments p
        LEFT JOIN single_sessions s ON s.id=p.session_id
        WHERE p.session_id IS NOT NULL AND s.id IS NULL''').fetchall()
    report = dict(schema_before=before.execute('PRAGMA user_version').fetchone()[0],
                  schema_after=8, integrity='ok', foreign_key_violations=0,
                  all_existing_business_records_preserved=True,
                  existing_outbox_rows_preserved=True,
                  old_tables=counts, added_user_records=additions,
                  allowed_changes=allowed, new_tables={t: counts[t]['count'] for t in
                      ['session_prices', 'session_price_changes', 'single_sessions']},
                  outbox_states_before=dict(before.execute('SELECT state,COUNT(*) FROM sync_outbox GROUP BY state')),
                  outbox_states=dict(after.execute('SELECT state,COUNT(*) FROM sync_outbox GROUP BY state')),
                  snapshot=str(snapshot))
Path(report_path).write_text(json.dumps(report, indent=2), encoding='utf-8')
print(json.dumps({k: v for k, v in report.items() if k != 'old_tables'}, indent=2))
