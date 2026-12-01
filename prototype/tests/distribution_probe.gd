extends SceneTree
const SIM=preload("res://sim.gd")
func _initialize():
	var counts={"assigned":0,"rest":0,"aid":0,"claim":0,"refuse":0}
	for seed in range(1000):
		var s=SIM.new();s.new_game(seed);s.execute(s.default_board())
		for ev in s.last_debug:
			counts[ev.selected]=int(counts[ev.selected])+1
	print("ACTION_HISTOGRAM seed=0..999 "+JSON.stringify(counts))
	quit()
