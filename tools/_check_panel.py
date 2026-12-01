import subprocess
from pathlib import Path
G=Path(r"D:\saint_ruin\tools\godot\godot_console.exe"); P=Path(r"D:\shift-pixel\prototype")
code = """extends SceneTree
const SIM=preload("res://sim.gd")
const FACTORY=preload("res://resident_factory.gd")
func _initialize() -> void:
	call_deferred("go")
func go() -> void:
	var f=FACTORY.new()
	f.setup(20261108)
	var r=f.make_roster(8,20261108)
	var sim=SIM.new()
	sim.new_game(20261108)
	sim.state.residents=r
	sim.state.profile_notes["resident_01"]=["x"]
	var vp=sim.visible_profile("resident_01")
	var SK=preload("res://skill_system.gd")
	var rows=SK.profile(vp.skills_detail)
	print("CHK rows=",rows.size())
	for row in rows:
		print("CHK row id=",row.id," prof=",row.proficiency," lv=",row.level_name)
	quit(0)
"""
(P/"tests"/"_chk2.gd").write_text(code, encoding="utf-8")
rr=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_chk2.gd"],capture_output=True,timeout=300)
tt=rr.stdout.decode("utf-8",errors="replace")
Path(r"D:\shift-pixel\.tmp_chk2.txt").write_text(tt,encoding="utf-8")
print("ok")
