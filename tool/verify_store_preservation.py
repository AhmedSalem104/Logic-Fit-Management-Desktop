"""Read-only final preservation evidence. Never opens the real DB through Drift."""
from pathlib import Path
from zipfile import ZipFile
import hashlib
import json
import sqlite3
import os
from datetime import datetime, timezone

root=Path(__file__).resolve().parent.parent
evidence=root/"dist/.evidence/store-v9"
baseline=root/"dist/.evidence/store-p0/checkpoint.json"
checkpoint=json.loads(baseline.read_text(encoding="utf-8-sig"))
real=Path(os.environ["TEMP"])/"top-gym-alpha/top_gym_alpha.sqlite"

def snap(path):
    connection=sqlite3.connect(path.resolve().as_uri()+"?mode=ro",uri=True)
    connection.execute("BEGIN")
    try:
        tables={}
        for (table,) in connection.execute("SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name"):
            rows=sorted(json.dumps(list(row),ensure_ascii=False,separators=(",",":"),default=str)
                        for row in connection.execute('SELECT * FROM "'+table.replace('"','""')+'"'))
            tables[table]={"rows":len(rows),"sha256":hashlib.sha256("\n".join(rows).encode()).hexdigest()}
        return {
            "version":connection.execute("PRAGMA user_version").fetchone()[0],
            "integrity":connection.execute("PRAGMA integrity_check").fetchone()[0],
            "foreign_keys":len(connection.execute("PRAGMA foreign_key_check").fetchall()),
            "outbox_states":dict(connection.execute("SELECT state,count(*) FROM sync_outbox GROUP BY state")),
            "tables":tables,
        }
    finally: connection.close()

before=snap(Path(checkpoint["databaseBackup"]))
after=snap(real)
manifest=json.loads((root/"dist/TOP-GYM/release-manifest.json").read_text(encoding="utf-8-sig"))
runtime=[]
for item in manifest["runtime"]:
    path=root/"dist/TOP-GYM"/item["path"]
    runtime.append({"path":item["path"],"matches":path.exists() and hashlib.sha256(path.read_bytes()).hexdigest().upper()==item["sha256"].upper()})
output={
    "checked_at":datetime.now(timezone.utc).isoformat(),
    "read_only":True,"real_database":str(real),
    "historical_tables_equal":before["tables"]==after["tables"],
    "before":before,"after":after,
    "installed_version":manifest["version"],"runtime":runtime,
    "installed_runtime_matches_manifest":all(r["matches"] for r in runtime),
}
(evidence/"preservation-final.json").write_text(json.dumps(output,indent=2),encoding="utf-8")
with ZipFile(checkpoint["sourceBackup"]) as z:
    old={n:hashlib.sha256(z.read(n)).hexdigest() for n in z.namelist() if not n.endswith("/")}
changed=[]
for folder in ["lib","test","integration_test","docs/store","tool"]:
    for path in sorted((root/folder).rglob("*")):
        if not path.is_file() or "/failures/" in path.as_posix(): continue
        name=path.relative_to(root).as_posix()
        digest=hashlib.sha256(path.read_bytes()).hexdigest()
        if old.get(name)!=digest:
            changed.append({"path":name,"sha256":digest,"status":"changed" if name in old else "new_or_not_in_checkpoint"})
(evidence/"changed-files.json").write_text(json.dumps(changed,indent=2),encoding="utf-8")
print(json.dumps({k:output[k] for k in ["historical_tables_equal","installed_version","installed_runtime_matches_manifest"]}))
print(json.dumps({"schema":after["version"],"integrity":after["integrity"],"foreign_keys":after["foreign_keys"],"outbox_states":after["outbox_states"]}))
