import subprocess
from pathlib import Path
G=Path(r"D:\saint_ruin\tools\godot\godot_console.exe"); P=Path(r"D:\shift-pixel\prototype")
code = '''extends SceneTree
const SIM=preload("res://sim.gd")
func _initialize() -> void:
	call_deferred("go")
func go() -> void:
	var sim=SIM.new()
	sim.new_game(20261108)
	# 断供
	var surv=sim._survival_res
	for st in surv.resource.stacks:
		if str(st.kind) in ["food","processed_food","raw_food","filter"]:
			st.amount=0
			st.state="consumed"
	for i in range(30):
		if str(sim.state.phase)=="review":
			sim.acknowledge_review()
		if sim.state.finished: break
		var b=sim.default_board()
		sim.execute(b)
		if int(sim.state.survival.get("deaths",0))>0: break
	print("DE f1=",sim.state.finished," shift=",sim.state.shift," turn=",sim.state.turn," phase=",sim.state.phase)
	# 第三部分
	var guard=0
	while not sim.state.finished and guard<60:
		if str(sim.state.phase)=="review":
			sim.acknowledge_review()
		var b2=sim.default_board()
		var r=sim.execute(b2)
		guard+=1
	print("DE f2=",sim.state.finished," guard=",guard," phase=",sim.state.phase)
	print("DE has_ending=",sim.state.has("ending")," ending=",str(sim.state.ending).substr(0,100))
	quit(0)
'''
(P/"tests"/"_de.gd").write_text(code, encoding="utf-8")
rr=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_de.gd"],capture_output=True,timeout=180)
out=rr.stdout.decode("utf-8",errors="replace")
Path(r"D:\shift-pixel\.tmp_de.txt").write_text(out,encoding="utf-8")
print("done")
