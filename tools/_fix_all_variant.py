from pathlib import Path
import re
p = Path(r"D:\shift-pixel\prototype\graybox_3d_view.gd")
src = p.read_text(encoding="utf-8")
# 把所有 var x:=...manifest.get(...) 改成显式类型
src = src.replace('  var y: float = float(fl-1)*float(manifest.get("shell",{}).get("floor_height_m",3.6))\n  var room_h: int', '  var y: float = float(fl-1)*float(manifest.get("shell",{}).get("floor_height_m",3.6))\n  var room_h: int')
# 找出所有推断自 manifest.get 或 .get 的行
lines = src.split("\n")
for i, l in enumerate(lines):
    m = re.match(r'^(\s*)var (\w+):=(.*\.get\(.*)$', l)
    if m:
        indent, name, rest = m.groups()
        lines[i] = f'{indent}var {name}: Variant = {rest}'
p.write_text("\n".join(lines), encoding="utf-8")
print("fixed")
