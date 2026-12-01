import subprocess
from pathlib import Path
G=Path(r"D:\saint_ruin\tools\godot\godot_console.exe"); P=Path(r"D:\shift-pixel\prototype")
s=P/"tests"/"_mc.gd"
s.write_text('''extends SceneTree
const SIM=preload("res://sim.gd")
const SHELL=preload("res://game_shell.gd")
func _initialize() -> void:
	call_deferred("go")
func go() -> void:
	var sim=SIM.new()
	sim.new_game(20261108)
	if str(sim.state.phase)=="review": sim.acknowledge_review()
	sim.execute(sim.default_board())
	print("MC reports=",sim.state.reports.size())
	var with_pair=0
	for r in sim.state.reports:
		if str(r.get("pair_id",""))!="": with_pair+=1
	print("MC with_pair=",with_pair)
	var shell=SHELL.new()
	shell.sim=sim
	root.add_child(shell)
	await process_frame
	print("MC has_report_view=",shell.has_method("_report_view"))
	for r in sim.state.reports:
		if str(r.get("pair_id",""))!="":
			var t=shell._report_view(r)
			print("MC rendered_len=",t.length())
			print("MC rendered_head=",t.substr(0,60))
			break
	quit(0)
''',encoding="utf-8")
r=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_mc.gd"],capture_output=True,timeout=300)
t=r.stdout.decode("utf-8",errors="replace")
Path(r"D:\shift-pixel\.tmp_mc.txt").write_text(t,encoding="utf-8")
for line in t.splitlines():
    if line.startswith("MC "): print(line[:100])
