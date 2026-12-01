import json,subprocess
from pathlib import Path
G=Path(r"D:\saint_ruin\tools\godot\godot_console.exe"); P=Path(r"D:\shift-pixel\prototype")
s=P/"tests"/"_dg.gd"
s.write_text('''extends SceneTree
const GEN=preload("res://room_graph_generator.gd")
func _initialize() -> void:
	var m=GEN.new().generate_versioned(3)
	print("DG rooms=",m.rooms.size())
	for r in m.rooms:
		if int(r.floor)==1:
			print("DG  ",r.id," area=",r.area_m2," rect=",r.rect)
	print("DG corridors:")
	for c in m.corridors:
		if int(c.floor)==1:
			print("DG  ",c.id," rect=",c.rect)
	print("DG open:")
	for a in m.open_areas:
		print("DG  ",a.id," rect=",a.rect)
	quit(0)
''',encoding="utf-8")
r=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_dg.gd"],capture_output=True,text=True,timeout=300)
for l in r.stdout.splitlines():
    if l.startswith("DG"): print(l)
