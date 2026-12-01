import json, pathlib

p = pathlib.Path(r"D:\shift-pixel\maker_project\shift_bound\schemas\settings.schema.json")
d = json.loads(p.read_text(encoding="utf-8"))
defs = d.get("$defs", {})
for key in ("sourceConfig", "sourceConfigSimple"):
    if key in defs:
        print("=" * 10, key)
        print(json.dumps(defs[key], ensure_ascii=False, indent=1)[:1600])