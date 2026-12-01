extends SceneTree
## 隔离不能被第二次生存抽取抵消：同一配送记录驱动实际结算。
const SIM = preload("res://sim.gd")
const SURV = preload("res://survival_layer.gd")
const HABITAT = preload("res://pcg_habitat.gd")
const FACTORY = preload("res://resident_factory.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("DELIVERY PASS | ", label)
	else:
		failures.append(label)
		printerr("DELIVERY FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var seed := 774211
	var habitat = HABITAT.new()
	check(habitat.setup(seed), "habitat_ready")
	var factory = FACTORY.new()
	factory.setup(seed)
	var roster: Array = factory.make_roster(1, seed)
	var sim = SIM.new()
	sim._layout_override = habitat
	sim.new_game(seed, roster)
	var surv = SURV.new()
	surv.setup(seed, habitat.manifest)
	check(surv.apply_starting_supplies(habitat.manifest, {"food": 2, "processed_food": 0, "water": 0, "filter": 0, "parts": 0, "tool": 0, "raw_food": 0}), "tiny_starting_inventory")
	sim._survival_res = surv
	var target: String = str(sim.state.residents[0].id)
	var board: Dictionary = sim.default_board()
	board["isolate"] = target
	board["reason"] = "配送闭环测试"
	sim.state.isolation[target] = {"until": 1, "reason": "配送闭环测试"}
	var before: Dictionary = surv.stocks_actual()
	var deliveries: Dictionary = sim._distribution(board, {"aid": 0, "care": 0})
	check(int(deliveries.get(target, {}).get("food", -1)) == 0, "isolation_without_care_blocks_food")
	check(int(deliveries.get(target, {}).get("water", -1)) == 0, "isolation_without_care_blocks_water")
	var settled: Dictionary = surv.settle_segment(sim.state.residents, 6.0, board, deliveries)
	var outcome: Dictionary = settled.outcomes[0]
	check(int(outcome.get("chain", []).filter(func(c): return str(c.get("stage", "")) == "food")[0].get("got", -1)) == 0, "survival_uses_delivery_record_without_redraw")
	check(int(outcome.get("chain", []).filter(func(c): return str(c.get("stage", "")) == "water")[0].get("got", -1)) == 0, "water_shortfall_not_refilled_by_second_draw")
	var after: Dictionary = surv.stocks_actual()
	check(int(after.get("food", 0)) == int(before.get("food", 0)), "blocked_food_remains_in_resource_world")
	check(int(sim.state.residents[0].get("shortage_streak", 0)) == 2, "isolation_shortfall_affects_survival_streak")
	print("DELIVERY SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)
