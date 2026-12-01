extends SceneTree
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
