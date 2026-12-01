import subprocess
from pathlib import Path
G=Path(r"D:\saint_ruin\tools\godot\godot_console.exe"); P=Path(r"D:\shift-pixel\prototype")
s=P/"tests"/"_vp3.gd"
s.write_text('''extends SceneTree
const SHELL=preload("res://game_shell.gd")
const SIM=preload("res://sim.gd")
const FACTORY=preload("res://resident_factory.gd")
func _initialize() -> void:
	call_deferred("go")
func go() -> void:
	var f=FACTORY.new(); f.setup(20261108)
	var r=f.make_roster(8,20261108)
	var sim=SIM.new(); sim.new_game(20261108); sim.state.residents=r
	var sh=SHELL.new(); root.add_child(sh); await process_frame
	sh.sim=sim
	var pid=str(r[0].id)
	var vp=sim.visible_profile(pid)
	print("VP3 pid=",pid," vp_keys=",vp.keys())
	print("VP3 has_sd=",vp.has("skills_detail")," sd_size=",vp.get("skills_detail",{}).size())
	print("VP3 has_goals=",vp.has("goals")," goals=",vp.get("goals",[]).size())
	quit(0)
''',encoding="utf-8")
rr=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_vp3.gd"],capture_output=True,timeout=300)
tt=rr.stdout.decode("utf-8",errors="replace")
Path(r"D:\shift-pixel\.tmp_vp3b.txt").write_text(tt,encoding="utf-8")
print("done")
