import subprocess
from pathlib import Path
G=Path(r"D:\saint_ruin\tools\godot\godot_console.exe"); P=Path(r"D:\shift-pixel\prototype")
code = """extends SceneTree
const MATLIB=preload("res://material_library.gd")
func _initialize() -> void:
	call_deferred("go")
func go() -> void:
	var lib=MATLIB.new()
	var t=lib.make()
	print("DP keys=",t.keys())
	var v=preload("res://graybox_3d_view.gd").new()
	root.add_child(v)
	await process_frame
	var cnt=0
	for k in v.palette:
		var m=v.palette[k]
		print("DP ",k," tex=",m.albedo_texture!=null)
	quit(0)
"""
(P/"tests"/"_dp.gd").write_text(code, encoding="utf-8")
import subprocess
rr=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_dp.gd"],capture_output=True,timeout=300)
tt=rr.stdout.decode("utf-8",errors="replace")
Path(r"D:\shift-pixel\.tmp_dp.txt").write_text(tt,encoding="utf-8")
print("ok")
