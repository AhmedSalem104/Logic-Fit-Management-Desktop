import json
from pathlib import Path
root=Path(__file__).resolve().parent.parent
entries=json.loads((root/'tool/store_messages.json').read_text(encoding='utf-8'))
for index,locale in enumerate(('ar','en')):
    path=root/f'lib/l10n/app_{locale}.arb'
    data=json.loads(path.read_text(encoding='utf-8-sig'))
    data.update({key:values[index] for key,values in entries.items()})
    path.write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
