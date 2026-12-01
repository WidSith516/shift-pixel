import subprocess
from pathlib import Path
G=Path(r"D:\saint_ruin\tools\godot\godot_console.exe"); P=Path(r"D:\shift-pixel\prototype")
s=P/"tests"/"_lf.gd"
s.write_text('''extends SceneTree
const SIM=preload("res://sim.gd")
func _initialize() -> void:
	var sim=SIM.new()
	sim.new_game(20261108)
	# 先跑3段
	for i in range(3):
		if str(sim.state.phase)=="review": sim.acknowledge_review()
		sim.execute(sim.default_board())
	# 清空可消耗资源
	var surv=sim._survival_res
	if surv:
		for st in surv.resource.stacks:
			if str(st.kind) in ["food","processed_food","raw_food","filter"]:
				st.amount=0; st.state="consumed"
	var g=0
	while not sim.state.finished and g<40:
		if str(sim.state.phase)=="review": sim.acknowledge_review()
		var r=sim.execute(sim.default_board())
		g+=1
		if not r.ok:
			print("LF execute failed g=",g," err=",r.get("error",""))
			break
	print("LF g=",g," finished=",sim.state.finished," phase=",sim.state.phase," shift=",sim.state.shift," turn=",sim.state.turn," deaths=",sim.state.deaths.size())
	quit(0)
''',encoding="utf-8")
r=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_lf.gd"],capture_output=True,timeout=300)
t=r.stdout.decode("utf-8",errors="replace")
Path(r"D:\shift-pixel\.tmp_lf.txt").write_text(t,encoding="utf-8")
for line in t.splitlines():
    if line.startswith("LF "): print(line)
