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
	var p=sim.resident("resident_01")
	print("VP9 p_size=",p.size())
	print("VP9 p_id=",p.get("id","NONE"))
	print("VP9 p_name=",p.get("name","NONE"))
	print("VP9 p_has_skills_detail=",p.has("skills_detail"))
	print("VP9 p_skills=",p.get("skills",[]))
	print("VP9 p_skill_note=",p.get("skill_note","NONE"))
	print("VP9 p_boundary=",p.get("boundary","NONE"))
	print("VP9 p_coping=",p.get("coping","NONE"))
	print("VP9 p_institution_note=",p.get("institution_note","NONE"))
	print("VP9 p_history_level=",p.get("history_level","NONE"))
	print("VP9 p_last_action=",p.get("last_action","NONE"))
	print("VP9 profile_notes_has=",sim.state.profile_notes.has("resident_01"))
	quit(0)
"""
(P/"tests"/"_vp9.gd").write_text(code, encoding="utf-8")
rr=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_vp9.gd"],capture_output=True,timeout=300)
tt=rr.stdout.decode("utf-8",errors="replace")
Path(r"D:\shift-pixel\.tmp_vp9.txt").write_text(tt,encoding="utf-8")
print("ok")
