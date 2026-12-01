import json
d=json.load(open(r"D:\shift-pixel\maker_project\shift_habitat\assets\data\room_graph.json",encoding="utf-8"))
rooms={r["id"]:r for r in d["rooms"]}
# threshold vestibule vs contract geometry: is the vestibule touching both private rooms?
for vid in ["vestibule_a","vestibule_b","vestibule_c","vestibule_d"]:
    v=rooms[vid]; vr=v["rect"]
    vx0,vz0,vx1,vz1=vr[0],vr[1],vr[0]+vr[2],vr[1]+vr[3]
    touching=[]
    for r in d["rooms"]:
        if r["privacy"]!="private" or r["unit_id"]!=v["unit_id"]: continue
        rr=r["rect"]; rx0,rz0,rx1,rz1=rr[0],rr[1],rr[0]+rr[2],rr[1]+rr[3]
        gap_z=max(0,max(vz0-rz1,rz0-vz1)); gap_x=max(0,max(vx0-rx1,rx0-vx1))
        touching.append((r["id"],round(gap_x,3),round(gap_z,3)))
    print(vid,"rect",vr,"privates gap(x,z)",touching)
