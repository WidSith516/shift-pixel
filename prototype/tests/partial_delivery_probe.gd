extends SceneTree
const SIM = preload("res://sim.gd")
const SURV = preload("res://survival_layer.gd")
const RES = preload("res://resource_system.gd")
var failures: Array = []
func check(ok: bool, name: String) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok: failures.append(name)
func _initialize() -> void:
	var sim = SIM.new()
	sim.new_game(20261117, [], 2)
	var alive: Dictionary = sim.state.residents[0]
	var dead: Dictionary = sim.state.residents[1]
	alive.preference = "social"
	alive.fatigue = 20
	alive.unmet = 0
	dead.dead = true
	dead.fatigue = 31
	var resource = RES.new()
	resource.setup(5)
	resource.add_units("food", 1, "open")
	var survival = SURV.new()
	survival.resource = resource
	sim._survival_res = survival
	var board: Dictionary = sim.default_board()
	var delivery: Dictionary = sim._distribution(board, {"aid":0,"care":0})
	check(delivery.size() == 1 and not delivery.has(dead.id), "dead resident excluded from deliveries")
	check(int(delivery[alive.id].food) == 1 and int(delivery[alive.id].water) == 0, "available food delivered despite water shortage")
	check(int(alive.fatigue) == 20 and int(alive.unmet) == 0, "distribution does not double apply survival cost")
	var result: Dictionary = survival.settle_segment(sim.state.residents, 6.0, board, delivery)
	check(result.outcomes.size() == 1, "survival settles only living resident")
	check(int(alive.fatigue) == 26 and int(alive.unmet) == 1, "one missing water produces one shortage cost")
	check(int(dead.fatigue) == 31, "dead resident state unchanged")
	check(int(resource.actual_totals().get("food",0)) == 0, "food consumed once")
	print("PARTIAL DELIVERY SUMMARY | failures=%d" % failures.size())
	quit(0 if failures.is_empty() else 1)
