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
	var a=r[0]
	var b=r[1]
	var ev={"text":"test","severity":0.5}
	var pr=DR.build_system_prompt(a,b,ev,{},0)
	for w in ["抑郁","焦虑","障碍","诊断","症状","创伤后应激"]:
		if pr.contains(w):
			print("TP found=",w)
	var i=pr.find("临床")
	if i>0: print("TP ctx=",pr.substr(max(0,i-40),120))
	quit(0)
"""
(P/"tests"/"_tp.gd").write_text(code, encoding="utf-8")
rr=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_tp.gd"],capture_output=True,timeout=300)
tt=rr.stdout.decode("utf-8",errors="replace")
Path(r"D:\shift-pixel\.tmp_tp.txt").write_text(tt,encoding="utf-8")
print("ok")
