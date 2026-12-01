import subprocess
from pathlib import Path
G=Path(r"D:\saint_ruin\tools\godot\godot_console.exe"); P=Path(r"D:\shift-pixel\prototype")
code = """extends SceneTree
const SHELL=preload("res://game_shell.gd")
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
	var sh=SHELL.new()
	root.add_child(sh)
	await process_frame
	sh.sim=sim
	sim.state.residents=r
	sim.state.relationships={}
	for p in r:
		sim.state.relationships[str(p.id)]={}
		sim.state.profile_notes[str(p.id)]=[str(p.get("boundary",""))]
		sim.state.locations[str(p.id)]=0
	var pid=str(r[0].id)
	print("VP7 pid=",pid)
	print("VP7 resident_name=",sim.resident(pid).get("name","MISS"))
	var vp=sim.visible_profile(pid)
	print("VP7 vp_keys=",vp.keys().size())
	print("VP7 has_sd=",vp.has("skills_detail"))
	sh._select_person(pid,false)
	await process_frame
	var t=str(sh.person_copy.text)
	print("VP7 len=",t.length())
	print("VP7 has_record=",t.contains("还没有记录"))
	quit(0)
"""
(P/"tests"/"_vp7.gd").write_text(code, encoding="utf-8")
rr=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_vp7.gd"],capture_output=True,timeout=300)
tt=rr.stdout.decode("utf-8",errors="replace")
Path(r"D:\shift-pixel\.tmp_vp7.txt").write_text(tt,encoding="utf-8")
print("ok")
