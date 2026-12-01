import subprocess
from pathlib import Path
G=Path(r"D:\saint_ruin\tools\godot\godot_console.exe"); P=Path(r"D:\shift-pixel\prototype")
code = """extends SceneTree
const DDS=preload("res://disorder_defense_social.gd")
func _initialize() -> void:
	print("LOOP start")
	var i=0
	for cid in DDS.DISORDER_PROFILES:
		print("LOOP ",cid, " i=",i)
		i+=1
		if i>10: break
	print("LOOP done")
	quit(0)
"""
(P/"tests"/"_lt.gd").write_text(code, encoding="utf-8")
try:
    rr=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_lt.gd"],capture_output=True,timeout=60)
    tt=rr.stdout.decode("utf-8",errors="replace")
    Path(r"D:\shift-pixel\.tmp_lt.txt").write_text(tt,encoding="utf-8")
    print("done")
except subprocess.TimeoutExpired:
    print("TIMEOUT")
