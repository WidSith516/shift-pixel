import pathlib
import re

proto = pathlib.Path(r"D:\shift-pixel\prototype")
s = (proto / "room_graph_generator.gd").read_text(encoding="utf-8")

# 打印 _make_hotspots 函数体
m = re.search(r"func _make_hotspots\(\).*?(?=\nfunc )", s, re.S)
if m:
    print(m.group(0)[:2200])
