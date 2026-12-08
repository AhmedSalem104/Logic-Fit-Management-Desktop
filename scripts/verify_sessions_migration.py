"""Read-only verification of schema-8 upgrade against a verified v7 backup."""
import hashlib
import json
import sqlite3
import sys
from pathlib import Path


def connect(path):
    return sqlite3.connect(Path(path).resolve().as_uri() + '?mode=ro', uri=True)


def digest(db, table, columns):
    quoted = ','.join('"' + c.replace('"', '""') + '"' for c in columns)
    rows = db.execute(f'SELECT {quoted} FROM "{table}"').fetchall()
    encoded = sorted(repr(row).encode('utf-8') for row in rows)
    h = hashlib.sha256()
    for row in encoded:
        h.update(len(row).to_bytes(8, 'big'))
        h.update(row)
    return {'count': len(rows), 'sha256': h.hexdigest()}


before_path, after_path, report_path = sys.argv[1:4]
# A live application can append settings audit events after the task's backup.
# This explicit release option never permits edited/deleted audit rows or any
# financial, membership, account, attendance or outbox differences.
allow_settings_audit = sys.argv[4:] == ['--allow-appended-settings-audit']
with connect(before_path) as before, connect(after_path) as after:
    assert before.execute('PRAGMA user_version').fetchone()[0] == 7
    assert after.execute('PRAGMA user_version').fetchone()[0] == 8
    assert after.execute('PRAGMA integrity_check').fetchone()[0] == 'ok'
    assert not after.execute('PRAGMA foreign_key_check').fetchall()
    tables = [r[0] for r in before.execute(
        "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'")]
    fingerprints = {}
    appended_settings_audit = []
    for table in tables:
        columns = [r[1] for r in before.execute(f'PRAGMA table_info("{table}")')]
        old, new = digest(before, table, columns), digest(after, table, columns)
        if old != new and table == 'audit_logs' and allow_settings_audit:
            rows_before = before.execute('SELECT * FROM audit_logs').fetchall()
            rows_after = after.execute('SELECT * FROM audit_logs').fetchall()
            assert all(row in rows_after for row in rows_before), 'Audit history changed'
            for row in rows_after:
                if row in rows_before:
                    continue
                event = dict(zip(columns, row))
                assert event['action'] == 'updated'
                assert event['entity_type'] == 'system_settings'
                assert event['at'] >= max(r[columns.index('at')] for r in rows_before)
                prior = json.loads(event['prior_state_json'] or '{}')
                current = json.loads(event['next_state_json'] or '{}')
                changed = sorted(k for k in prior.keys() | current.keys()
                                 if prior.get(k) != current.get(k))
                assert all(k.startswith('system_settings.') for k in changed)
                appended_settings_audit.append({'at': event['at'], 'fields': changed})
            assert new['count'] == old['count'] + len(appended_settings_audit)
        else:
            assert old == new, f'Existing values changed in {table}'
        fingerprints[table] = new
    added = {}
    for table in ['session_prices', 'session_price_changes', 'single_sessions']:
        added[table] = after.execute(f'SELECT COUNT(*) FROM {table}').fetchone()[0]
        assert added[table] == 0, 'Unexpected session test/seed data in real database'
    report = dict(schema_before=7, schema_after=8, integrity='ok',
                  foreign_key_violations=0, all_existing_values_preserved=True,
                  old_tables=fingerprints, new_tables=added,
                  appended_settings_audit=appended_settings_audit,
                  outbox_states=dict(after.execute('SELECT state,COUNT(*) FROM sync_outbox GROUP BY state')))
Path(report_path).write_text(json.dumps(report, indent=2), encoding='utf-8')
print(json.dumps({k: v for k, v in report.items() if k != 'old_tables'}, indent=2))
