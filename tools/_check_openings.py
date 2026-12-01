import json
d=json.load(open(r"D:\shift-pixel\maker_project\shift_habitat\assets\data\room_graph.json",encoding="utf-8"))
for r in d["rooms"]:
    if r["privacy"]=="threshold":
        print(r["id"], "openings:", json.dumps(r.get("openings"),ensure_ascii=False))
