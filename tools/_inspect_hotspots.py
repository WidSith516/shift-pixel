import pathlib
import re

proto = pathlib.Path(r"D:\shift-pixel\prototype")
s = (proto / "room_graph_generator.gd").read_text(encoding="utf-8")

# hotspot 种类
kinds = sorted(set(re.findall(r'"(hotspot_[a-z_]+)"', s)))
print("hotspot kinds:", kinds)

# 房间 kinds
rk = sorted(set(re.findall(r'"(room_[a-z_]+)"', s)))
print("room kinds:", rk[:20])

# ZONE / ROOM_INFO
for name in ["world_systems.gd"]:
    p = proto / name
    if p.exists():
        t = p.read_text(encoding="utf-8")
        m = re.search(r"ZONE_ROOMS\s*=\s*\[(.*?)\]", t, re.S)
        if m:
            print("ZONE_ROOMS:", re.sub(r"\s+", " ", m.group(1))[:300])
