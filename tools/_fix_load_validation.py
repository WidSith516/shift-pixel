import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\sim.gd")
s = p.read_text(encoding="utf-8")

old = '\tif not parsed.get("residents",null) is Array or parsed.residents.size()!=6 or not parsed.get("stock",null) is Dictionary:'
new = ('\t# 名单人数由剧本决定（5–12），存档校验不能写死 6，否则 8 人局一读档就被判损坏。\n'
       '\tif not parsed.get("residents",null) is Array or parsed.residents.size() < 1 '
       'or not parsed.get("stock",null) is Dictionary:')
assert old in s, "validation line not found"
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8")
print("load_game validation de-hardcoded")

# 同类问题再扫一遍：任何 .size()!=N 的存档/人数假设
import re
for f in pathlib.Path(r"D:\shift-pixel\prototype").rglob("*.gd"):
    t = f.read_text(encoding="utf-8", errors="replace")
    for i, line in enumerate(t.splitlines(), 1):
        if re.search(r"residents\.size\(\)\s*!=\s*\d", line) or re.search(r"size\(\)\s*!=\s*6\b", line):
            print("  remaining:", f.name, i, line.strip()[:80])