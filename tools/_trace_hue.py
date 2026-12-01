import subprocess
from pathlib import Path
G=Path(r"D:\saint_ruin\tools\godot\godot_console.exe"); P=Path(r"D:\shift-pixel\prototype")
code = """extends SceneTree
const PG=preload("res://psyche_graph.gd")
func _initialize() -> void:
	call_deferred("go")
func go() -> void:
	var calm={"tension":0.2,"trust":70,"solidarity":70,"fatigue":20,"anger":10}
	var tense={"tension":0.95,"trust":10,"anger":90,"solidarity":10,"fatigue":80}
	var a=PG.compute_hue(calm)
	var b=PG.compute_hue(tense)
	print("TH calm h=",a.h," s=",a.s," v=",a.v," hex=",a.hex)
	print("TH tense h=",b.h," s=",b.s," v=",b.v," hex=",b.hex)
	var d=absf(float(a.h)-float(b.h))
	print("TH dh=",d)
	quit(0)
"""
(P/"tests"/"_th.gd").write_text(code, encoding="utf-8")
import subprocess
rr=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_th.gd"],capture_output=True,timeout=60)
print(rr.stdout.decode("utf-8",errors="replace"))
