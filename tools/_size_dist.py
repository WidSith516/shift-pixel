import json
d=json.load(open(r"D:\shift-pixel\maker_project\shift_habitat\assets\data\room_graph.json",encoding="utf-8"))
print("gen=",d.get("generator_version"))
print("--- floor1 majors ---")
for r in d["rooms"]:
    if r.get("floor")==1 and r.get("major"):
        print(f'{r["id"]:16s} area={r.get("area_m2",0):7.2f}  w={r["rect"][2]:5.1f} d={r["rect"][3]:5.1f}')
