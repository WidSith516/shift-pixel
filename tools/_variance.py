import json,subprocess,os
from pathlib import Path
G=Path(r"D:\saint_ruin\tools\godot\godot_console.exe"); P=Path(r"D:\shift-pixel\prototype")
script=P/"tests"/"_var_probe.gd"
script.write_text('extends SceneTree\nconst GEN=preload("res://room_graph_generator.gd")\nfunc _initialize() -> void:\n\tvar out=[]\n\tfor s in [1,2,3,4,5,20261108]:\n\t\tvar m=GEN.new().generate_versioned(s)\n\t\tvar rows=[]\n\t\tfor r in m.rooms:\n\t\t\tif int(r.get("floor",0))==1 and bool(r.get("major",false)):\n\t\t\t\trows.append([str(r.id),float(r.area_m2),float(r.rect[2]),float(r.rect[3])])\n\t\tout.append({"seed":s,"rooms":rows})\n\tprint("VAR_JSON ",JSON.stringify(out))\n\tquit(0)\n',encoding="utf-8")
env=dict(os.environ); env["SHIFT_SEED"]="20261108"
r=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_var_probe.gd"],capture_output=True,text=True,timeout=300,env=env)
line=[l for l in r.stdout.splitlines() if l.startswith("VAR_JSON")]
d=json.loads(line[0][9:])
for s in d:
    depths=[x[3] for x in s["rooms"]]
    areas=[x[1] for x in s["rooms"]]
    print(f'seed {s["seed"]:>9}: depths {sorted(set(depths))}  area {min(areas):.1f}-{max(areas):.1f}  n={len(areas)}')
