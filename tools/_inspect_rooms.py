import pathlib
import re

proto = pathlib.Path(r"D:\shift-pixel\prototype")
s = (proto / "room_graph_generator.gd").read_text(encoding="utf-8")

# 找房间类型/用途字段
for key in ["room_type", "\"kind\"", "purpose", "function", "privacy", "clearance"]:
    hits = re.findall(r".{0,50}" + re.escape(key) + r".{0,70}", s)
    if hits:
        print("=" * 8, key, len(hits))
        for h in hits[:3]:
            print("   ", h.replace("\n", " ")[:130])
