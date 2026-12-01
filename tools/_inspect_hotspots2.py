import pathlib
import re

proto = pathlib.Path(r"D:\shift-pixel\prototype")
s = (proto / "room_graph_generator.gd").read_text(encoding="utf-8")

# 找所有 hotspot_xxx 出现上下文
for m in list(re.finditer(r".{0,60}hotspot.{0,80}", s)):
    txt = m.group(0).replace("\n", " ")
    print(txt[:140])
