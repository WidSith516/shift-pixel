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
	var res=sim.resident(pid)
	print("VP8 res_empty=",res.is_empty())
	print("VP8 res_id=",res.get("id","NONE"))
	var vp=sim.visible_profile(pid)
	print("VP8 vp_empty=",vp.is_empty())
	print("VP8 vp_size=",vp.size())
	print("VP8 vp_has_name=",vp.has("name"))
	print("VP8 vp_name=",vp.get("name","NONE"))
	print("VP8 vp_sd_type=",typeof(vp.get("skills_detail",null)))
	quit(0)
"""
(P/"tests"/"_vp8.gd").write_text(code, encoding="utf-8")
rr=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_vp8.gd"],capture_output=True,timeout=300)
tt=rr.stdout.decode("utf-8",errors="replace")
Path(r"D:\shift-pixel\.tmp_vp8.txt").write_text(tt,encoding="utf-8")
print("ok")
