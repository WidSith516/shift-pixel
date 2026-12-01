import json,sys
p=sys.argv[1]
d=json.load(open(p,encoding="utf-8"))
walls={"n","s","e","w"}; priv={"public","permission","private","threshold"}
bad=[]
for door in d["doors"]:
    if door["wall"] not in walls: bad.append(("door_wall",door["id"],door["wall"]))
for room in d["rooms"]:
    if room["privacy"] not in priv: bad.append(("privacy",room["id"],room["privacy"]))
for room in d["rooms"]:
    for door in room["doors"]:
        if door["wall"] not in walls: bad.append(("room_door_wall",room["id"],door["wall"]))
print("observer present:", bool(d.get("observer")), "room_id:", d.get("observer",{}).get("room_id"))
print("contract violations:", bad[:10], "count", len(bad))
print("stairs footprints:", [s["footprint"] for s in d["stairs"]])
print("stair widths:", [s.get("width") for s in d["stairs"]])
print("top-level missing:", [k for k in ["schema","generator_version","seed_text","floors","major_room_count","resident_count","shell","rooms","rooms_manifest","doors","corridors","stairs","obstacles","hotspots","observer","nodes","edges","spawn_anchors","navigation","constraints","alterations"] if k not in d])
print("rooms_manifest == rooms:", d["rooms_manifest"]==d["rooms"])
