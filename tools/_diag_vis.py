import subprocess
from pathlib import Path
G=Path(r"D:\saint_ruin\tools\godot\godot_console.exe"); P=Path(r"D:\shift-pixel\prototype")
s=P/"tests"/"_vp.gd"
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
	sh._select_person(str(r[0].id),false)
	await process_frame
	var t=str(sh.person_copy.text)
	print("VP len=",t.length())
	print("VP has_skill=",t.contains("手上有哪几样活"))
	print("VP has_goal=",t.contains("他自己想要的"))
	var idx=t.find("手上有哪几样活")
	print("VP snippet=",t.substr(idx,200))
	quit(0)
''',encoding="utf-8")
rr=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_vp.gd"],capture_output=True,timeout=300)
tt=rr.stdout.decode("utf-8",errors="replace")
Path(r"D:\shift-pixel\.tmp_vp.txt").write_text(tt,encoding="utf-8")
for line in tt.splitlines():
    if line.startswith("VP "): print(line[:300])
