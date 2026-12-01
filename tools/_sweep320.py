import json,subprocess
from pathlib import Path
G=Path(r"D:\saint_ruin\tools\godot\godot_console.exe"); P=Path(r"D:\shift-pixel\prototype")
s=P/"tests"/"_sw.gd"
s.write_text('''extends SceneTree
const GEN=preload("res://room_graph_generator.gd")
func _initialize() -> void:
	var bad=[]
	for sd in range(100,420):
		var m=GEN.new().generate_versioned(sd)
		if not m.validation.is_empty():
			bad.append([sd,m.validation])
	print("SW_BAD ",JSON.stringify(bad.slice(0,6)))
	print("SW_COUNT ",bad.size())
	quit(0)
''',encoding="utf-8")
r=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_sw.gd"],capture_output=True,text=True,timeout=900)
for l in r.stdout.splitlines():
    if l.startswith("SW_"): print(l[:600])
