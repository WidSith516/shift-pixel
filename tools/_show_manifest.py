import json, pathlib

m = json.loads(pathlib.Path(r"D:\shift-pixel\deliverables\screenshots_v0.4\manifest.json").read_text(encoding="utf-8"))
print("groups", m["groups"])
for f in m["files"]:
    print(f"{f['group']:8s} {f['key'][:24]:24s} {f['bytes']:>7d}B colors={f.get('colors')}")