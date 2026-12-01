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
	print("DG start shift=",sim.state.shift," turn=",sim.state.turn," phase=",sim.state.phase)
	for i in range(12):
		if str(sim.state.phase)=="review":
			sim.acknowledge_review()
		var b=sim.default_board()
		var r=sim.execute(b)
		print("DG i=",i," ok=",r.get("ok",false)," err=",str(r.get("errors",[]))," shift=",sim.state.shift," turn=",sim.state.turn," phase=",sim.state.phase," fin=",sim.state.finished)
		if sim.state.finished: break
	quit(0)
'''
(P/"tests"/"_dg.gd").write_text(code, encoding="utf-8")
rr=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_dg.gd"],capture_output=True,timeout=120)
out=rr.stdout.decode("utf-8",errors="replace")
Path(r"D:\shift-pixel\.tmp_dg.txt").write_text(out,encoding="utf-8")
print("done")
