extends SceneTree
## 统一资源权威探针：场景物资 → 实际资源栈 → 生存消耗必须是同一账本。
const SIM = preload("res://sim.gd")
const SCEN = preload("res://scenario_library.gd")
const FACTORY = preload("res://resident_factory.gd")
const HABITAT = preload("res://pcg_habitat.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("AUTH PASS | ", label)
	else:
		failures.append(label)
		printerr("AUTH FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var seed := 20261108
	var scenario: Dictionary = SCEN.by_id("intake_standard")
	var factory = FACTORY.new()
	factory.setup(seed)
	var roster: Array = factory.make_roster(SCEN.resident_count(scenario), seed)
	var habitat = HABITAT.new()
	check(habitat.setup(seed), "habitat_ready")
	var sim = SIM.new()
	sim._layout_override = habitat
	sim.new_game(seed, roster)
	var manifest: Dictionary = habitat.manifest
	var survival = preload("res://survival_layer.gd").new()
	survival.setup(seed, manifest)
	sim._survival_res = survival
	var supplies: Dictionary = SCEN.starting_supplies(scenario)
	check(survival.apply_starting_supplies(manifest, supplies), "starting_supplies_seeded_into_resource_world")
	var stack_ids: Dictionary = {}
	var ids_unique := true
	for stack in survival.resource.stacks:
		var sid := str(stack.get("id", ""))
		if sid.is_empty() or stack_ids.has(sid):
			ids_unique = false
			break
		stack_ids[sid] = true
	check(ids_unique, "resource_stack_ids_unique")
	var before: Dictionary = survival.stocks_actual()
	check(int(before.get("food", 0)) == int(supplies.get("food", 0)), "food_matches_scenario_supply")
	check(int(before.get("water", 0)) == int(supplies.get("water", 0)), "water_matches_scenario_supply")
	var residents: Array = sim.state.residents
	var board: Dictionary = sim.default_board()
	var result: Dictionary = survival.settle_segment(residents, 6.0, board)
	var after: Dictionary = survival.stocks_actual()
	check(result.outcomes.size() == residents.size(), "each_resident_consumes_from_same_resource")
	check(int(after.get("food", 0)) < int(before.get("food", 0)), "food_decreases_in_authoritative_resource")
	check(int(after.get("water", 0)) < int(before.get("water", 0)) or int(after.get("filter", 0)) < int(before.get("filter", 0)), "water_or_filter_decreases_in_authoritative_resource")
	print("AUTH SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)
