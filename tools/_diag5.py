import subprocess
from pathlib import Path
G=Path(r"D:\saint_ruin\tools\godot\godot_console.exe"); P=Path(r"D:\shift-pixel\prototype")
s=P/"tests"/"_dg.gd"
s.write_text('''extends SceneTree
const GEN=preload("res://room_graph_generator.gd")
func _initialize() -> void:
	var g=GEN.new()
	var m=g.generate_versioned(3)
	var found=false
	for r in m.rooms:
		if str(r.id)=="lounge": found=true
	print("DG_LOUNGE_PLACED ",found)
	var lspec={}
	for sp in g.FLOOR1_SPECS:
		if str(sp.id)=="lounge": lspec=sp
	print("DG_LOUNGE_SPEC ",lspec)
	# 重跑一次 band plan 看南侧参数
	print("DG_BAND_PLAN ",JSON.stringify(g._band_plan))
	quit(0)
''',encoding="utf-8")
r=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_dg.gd"],capture_output=True,text=True,timeout=300)
for l in r.stdout.splitlines():
    if l.startswith("DG_"): print(l[:400])
