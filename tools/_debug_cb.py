import subprocess
from pathlib import Path
G=Path(r"D:\saint_ruin\tools\godot\godot_console.exe"); P=Path(r"D:\shift-pixel\prototype")
code = """extends SceneTree
const CB=preload("res://comorbidity.gd")
func _initialize() -> void:
	call_deferred("go")
func go() -> void:
	CB.setup()
	print("DBG cond=",CB.conditions.size())
	var single=[{"id":"denial","weight":1.0,"role":"primary"}]
	print("DBG denial exists=",CB.conditions.has("denial"))
	var d=CB.merged_defense_weights(single)
	print("DBG d=",d)
	quit(0)
"""
(P/"tests"/"_dbgc.gd").write_text(code, encoding="utf-8")
rr=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_dbgc.gd"],capture_output=True,timeout=60)
print(rr.stdout.decode("utf-8",errors="replace"))
