import subprocess
from pathlib import Path
G=Path(r"D:\saint_ruin\tools\godot\godot_console.exe"); P=Path(r"D:\shift-pixel\prototype")
code = r'''extends SceneTree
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
	sim.state.residents=r
	sim.state.relationships={}
	for p in r:
		sim.state.relationships[str(p.id)]={}
		sim.state.profile_notes[str(p.id)]=[str(p.get("boundary",""))]
		sim.state.locations[str(p.id)]=0
	var sh=SHELL.new()
	root.add_child(sh)
	await process_frame
	sh.sim=sim
	var pid=str(r[0].id)
	var vp=sim.visible_profile(pid)
	print("VP5 keys=",vp.keys().size()," has_sd=",vp.has("skills_detail"))
	sh._select_person(pid,false)
	await process_frame
	var t=str(sh.person_copy.text)
	print("VP5 len=",t.length())
	Path(r"D:\shift-pixel\.tmp_vp5.txt").write_text(t,encoding="utf-8")
	quit(0)
'''
(P/"tests"/"_vp5.gd").write_text(code, encoding="utf-8")
rr=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_vp5.gd"],capture_output=True,timeout=300)
tt=rr.stdout.decode("utf-8",errors="replace")
for l in tt.splitlines():
    if l.startswith("VP5 "): print(l)
