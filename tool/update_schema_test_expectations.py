from pathlib import Path
root=Path(__file__).resolve().parent.parent
for name in ['local_repository_test.dart','system_settings_test.dart','alpha_copy_migration_test.dart','branch_v7_copy_migration_test.dart','session_v8_migration_copy_test.dart','sessions_test.dart']:
    path=root/'test'/name
    text=path.read_text(encoding='utf-8')
    text=text.replace('expect(db.schemaVersion, 8)','expect(db.schemaVersion, 9)')
    text=text.replace("expect(after['user_version'], 8)","expect(after['user_version'], 9)")
    text=text.replace('expect(after.schemaVersion, 8)','expect(after.schemaVersion, 9)')
    text=text.replace(".single,\n          8,", ".single,\n          9,")
    text=text.replace(".single,\n            8,", ".single,\n            9,")
    text=text.replace("'schema_after': 8","'schema_after': 9")
    path.write_text(text,encoding='utf-8')
