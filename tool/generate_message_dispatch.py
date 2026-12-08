"""Generate the legacy message adapter from ARB; never edit generated Dart."""
import json, pathlib, re
root=pathlib.Path(__file__).resolve().parents[1]
index=json.loads((root/'lib/l10n/message_index.json').read_text(encoding='utf8'))
out=["// GENERATED from lib/l10n/*.arb by tool/generate_message_dispatch.py.",
     "import 'generated/app_localizations.dart';", "",
     "String resolveMessage(AppLocalizations strings, String key, List<String> arguments) => switch (key) {"]
catalog=json.loads((root/'lib/l10n/app_ar.arb').read_text(encoding='utf8'))
damaged = [
    key for key, text in catalog.items()
    if isinstance(text, str) and (re.search(r'[?]{3,}', text) or '\ufffd' in text)
]
if damaged:
    raise SystemExit(
        'Arabic localization contains replacement placeholders: '
        + ', '.join(damaged)
    )
stale = [text for text, key in index.items() if catalog.get(key) != text]
if stale:
    raise SystemExit(
        'Arabic message index is stale; regenerate it from the reviewed ARB values.'
    )
for key,text in catalog.items():
    if key.startswith('@'): continue
    placeholders=list(dict.fromkeys(re.findall(r'\{([^{}]+)\}',text)))
    # Legacy messages use positional argN placeholders. New ARB messages use
    # descriptive names; gen-l10n exposes those arguments alphabetically.
    if placeholders and all(re.fullmatch(r'arg\d+', value) for value in placeholders):
        placeholders.sort(key=lambda value: int(value[3:]))
    else:
        placeholders.sort()
    suffix='('+', '.join('arguments['+str(i)+']' for i, _ in enumerate(placeholders))+')' if placeholders else ''
    out.append(f"  '{key}' => strings.{key}{suffix},")
out += ["  _ => throw ArgumentError.value(key, 'key', 'Unknown localized message'),", "};", "", 'const legacyMessageKeys = <String, String>{']
for text,key in index.items():
    quote=json.dumps(text,ensure_ascii=False).replace('$',r'\$')
    out.append(f'  {quote}: \'{key}\',')
out.append('};\n')
(root/'lib/l10n/message_dispatch.g.dart').write_text('\n'.join(out),encoding='utf8')
