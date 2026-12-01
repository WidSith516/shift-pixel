import subprocess
from pathlib import Path
G=Path(r"D:\saint_ruin\tools\godot\godot_console.exe"); P=Path(r"D:\shift-pixel\prototype")
code = """extends SceneTree
const DR=preload("res://dynamic_response.gd")
const FACTORY=preload("res://resident_factory.gd")
func _initialize() -> void:
	call_deferred("go")
func go() -> void:
	var f=FACTORY.new()
	f.setup(20261108)
	var r=f.make_roster(2,20261108)
	var pr=DR.build_system_prompt(r[0],r[1],{"text":"test"},{"x":{}},0)
	print("SP<<<",pr,">>>")
	quit(0)
"""
(P/"tests"/"_sp.gd").write_text(code, encoding="utf-8")
rr=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_sp.gd"],capture_output=True,timeout=300)
tt=rr.stdout.decode("utf-8",errors="replace")
Path(r"D:\shift-pixel\.tmp_sp.txt").write_text(tt,encoding="utf-8")
print("ok")
