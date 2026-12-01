import json
p=r"D:\shift-pixel\maker_project\shift_habitat\assets\data\room_graph.json"
d=json.load(open(p,encoding="utf-8"))
print("keys:",sorted(d.keys()))
print("observer:",d.get("observer"))
print("door walls:",sorted({x["wall"] for x in d["doors"]}))
print("room door_wall:",sorted({str(x.get("door_wall")) for x in d["rooms"]}))
print("threshold keys:",[sorted(r.keys()) for r in d["rooms"] if r["privacy"]=="threshold"][:1])
print("sample door:",json.dumps(d["doors"][0],ensure_ascii=False))
print("counts:",len(d["rooms"]),len(d["doors"]),len(d["corridors"]),len(d["stairs"]),len(d["obstacles"]),len(d["hotspots"]),len(d["spawn_anchors"]))
print("validation:",d.get("validation"),"valid:",d.get("valid"))
print("route_summary:",json.dumps(d.get("route_summary"),ensure_ascii=False))
