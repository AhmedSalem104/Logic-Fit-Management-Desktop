"""Read-only v8 -> v9 installation verification against a consistent backup."""
import json
import sqlite3
import sys
from datetime import datetime, timezone
from pathlib import Path

from verify_release_data import inspect


def main():
    before_path, active_path, report_path = map(Path, sys.argv[1:])
    before, after = inspect(before_path), inspect(active_path)
    assert before['schema_version'] == 8, 'Expected verified v8 backup'
    assert after['schema_version'] == 9, 'Installed application did not migrate to v9'
    assert after['integrity'] == 'ok'
    assert after['foreign_key_violations'] == 0
    changed = [name for name, value in before['tables'].items()
               if after['tables'].get(name) != value]
    assert not changed, 'Existing table data changed: ' + ', '.join(changed)
    assert before['outbox_states'] == after['outbox_states']
    added = {name: value for name, value in after['tables'].items()
             if name not in before['tables']}
    assert added and all(name.startswith('store_') for name in added)
    assert all(value['count'] == 0 for name, value in added.items()
               if name != 'store_locations'), 'Unexpected Store data on installation'
    with sqlite3.connect(active_path.resolve().as_uri() + '?mode=ro', uri=True) as db:
        view_names = {r[0] for r in db.execute(
            "SELECT name FROM sqlite_master WHERE type='view'")}
        assert {'logic_collections', 'logic_refunds', 'store_invoice_due',
                'store_valid_money_movements'} <= view_names
    report = {
        'checked_at': datetime.now(timezone.utc).isoformat(),
        'backup': str(before_path), 'database': str(active_path),
        'schema_before': 8, 'schema_after': 9,
        'integrity': 'ok', 'foreign_key_violations': 0,
        'all_existing_tables_and_cells_identical': True,
        'outbox_ids_payloads_states_unchanged': True,
        'before': before, 'after': after, 'new_tables': added,
    }
    report_path.write_text(json.dumps(report, indent=2), encoding='utf-8')
    print(json.dumps({key: report[key] for key in [
        'schema_before', 'schema_after', 'integrity', 'foreign_key_violations',
        'all_existing_tables_and_cells_identical',
        'outbox_ids_payloads_states_unchanged']}))
    print(json.dumps({'historical_tables': len(before['tables']),
                      'store_tables': len(added), 'outbox': after['outbox_states']}))


if __name__ == '__main__':
    main()
