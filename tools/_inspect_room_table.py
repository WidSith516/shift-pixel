import pathlib
import re

proto = pathlib.Path(r"D:\shift-pixel\prototype")
s = (proto / "room_graph_generator.gd").read_text(encoding="utf-8")

# 找房间模板表（含 tier / privacy）
m = re.search(r"\[\s*\n?\s*\{\"id\": \"[a-z_]+\", \"tier\".*?\]", s, re.S)
if m:
    print(m.group(0)[:1800])
else:
    # 逐行找
    for line in s.splitlines():
        if '"tier"' in line:
            print(line.strip()[:110])
