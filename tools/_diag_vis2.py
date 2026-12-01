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
	# 检查 ecology actors
	print("D2 ecology_exists=", sh.ecology != null)
	if sh.ecology != null:
		print("D2 actors_keys=", sh.ecology.actors.keys().size())
		print("D2 has_resident01=", sh.ecology.actors.has("resident_01"))
	var vp=sim.visible_profile("resident_01")
	print("D2 vp_size=", vp.size())
	print("D2 vp_has_sd=", vp.has("skills_detail"))
	sh._select_person("resident_01", false)
	await process_frame
	print("D2 text_len=", str(sh.person_copy.text).length())
	quit(0)
"""
(P/"tests"/"_d2.gd").write_text(code, encoding="utf-8")
rr=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_d2.gd"],capture_output=True,timeout=300)
tt=rr.stdout.decode("utf-8",errors="replace")
Path(r"D:\shift-pixel\.tmp_d2.txt").write_text(tt,encoding="utf-8")
print("ok")
