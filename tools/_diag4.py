import subprocess
from pathlib import Path
G=Path(r"D:\saint_ruin\tools\godot\godot_console.exe"); P=Path(r"D:\shift-pixel\prototype")
s=P/"tests"/"_dg.gd"
s.write_text('''extends SceneTree
const GEN=preload("res://room_graph_generator.gd")
func _initialize() -> void:
	var g=GEN.new()
	var m=g.generate_versioned(3)
	# 打印南侧可用带与占用
	var south_rows=[]
	for r in m.rooms:
		if int(r.floor)==1 and float(r.rect[1])<0:
			south_rows.append([str(r.id),float(r.rect[0]),float(r.rect[1]),float(r.rect[2]),float(r.rect[3])])
	south_rows.sort_custom(func(a,b): return a[1]<b[1])
	print("DG_SOUTH:")
	for r in south_rows:
		print("DG_SOUTH ",r[0]," x=",r[1]," z=",r[2]," w=",r[3]," d=",r[4])
	print("DG_OVERFLOW ",g._overflow_specs.size())
	for s2 in g._overflow_specs:
		print("DG_OVERFLOW ",s2)
	quit(0)
''',encoding="utf-8")
r=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_dg.gd"],capture_output=True,text=True,timeout=300)
for l in r.stdout.splitlines():
    if l.startswith("DG_"): print(l)
