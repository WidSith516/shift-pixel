import subprocess
from pathlib import Path
G=Path(r"D:\saint_ruin\tools\godot\godot_console.exe"); P=Path(r"D:\shift-pixel\prototype")
code = """extends SceneTree
const DDS=preload("res://disorder_defense_social.gd")
func _initialize() -> void:
	print("STEP1")
	var p={"id":"a","name":"A","psyche":{"condition_id":"hypervigilance"},"defense_state":{"active":{"scanning":{"intensity":0.5}},"accumulators":{},"history":[]}}
	print("STEP2")
	var e=DDS.effective_defense_intensity(p,"scanning")
	print("STEP3 ",e)
	var c=DDS.check_coherence(p)
	print("STEP4 ",c)
	var a=DDS.disorder_accommodations("hypervigilance")
	print("STEP5 ",a.keys())
	var f=DDS.full_profile(p)
	print("STEP6 ",f.keys())
	quit(0)
"""
(P/"tests"/"_st.gd").write_text(code, encoding="utf-8")
try:
    rr=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_st.gd"],capture_output=True,timeout=60)
    tt=rr.stdout.decode("utf-8",errors="replace")
    Path(r"D:\shift-pixel\.tmp_st.txt").write_text(tt,encoding="utf-8")
    print("done")
except subprocess.TimeoutExpired:
    print("TIMEOUT - hangs somewhere")
