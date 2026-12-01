import pathlib
import re

proto = pathlib.Path(r"D:\shift-pixel\prototype")

for name in ["comorbidity.gd", "collapse_system.gd"]:
    p = proto / name
    if not p.exists():
        print(name, "missing")
        continue
    s = p.read_text(encoding="utf-8")
    print("=" * 20, name, len(s.splitlines()), "lines")
    # 打印所有形如 "id": { 的键
    keys = re.findall(r'^\s*"([a-z_0-9]+)":\s*\{', s, re.M)
    print("keys:", keys[:30])
    m = re.search(r"static func all_ids\(\).*?return\s*\[(.*?)\]", s, re.S)
    if m:
        print("all_ids:", m.group(1).strip()[:300])

# hotspot 定义
g = proto / "room_graph_generator.gd"
s = g.read_text(encoding="utf-8")
print("=" * 20, "hotspot refs")
for m in list(re.finditer(r'hotspot[a-zA-Z_]*', s))[:12]:
    print(" ", m.group(0))
