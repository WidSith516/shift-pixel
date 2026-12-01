import json,subprocess,os
from pathlib import Path
G=Path(r"D:\saint_ruin\tools\godot\godot_console.exe"); P=Path(r"D:\shift-pixel\prototype")
s=P/"tests"/"_bs.gd"
s.write_text('''extends SceneTree
const GEN=preload("res://room_graph_generator.gd")
func _initialize() -> void:
	var out=[]
	for sd in [0,3,99,256]:
		var m=GEN.new().generate_versioned(sd)
		out.append({"seed":sd,"valid":m.validation,"rooms":m.rooms.size()})
	print("BS_JSON ",JSON.stringify(out))
	quit(0)
''',encoding="utf-8")
r=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_bs.gd"],capture_output=True,text=True,timeout=300)
for line in r.stdout.splitlines():
    if line.startswith("BS_JSON"):
        for e in json.loads(line[8:]):
            print(e["seed"], "rooms",e["rooms"], "->", e["valid"])
