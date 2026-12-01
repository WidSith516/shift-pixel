extends SceneTree
const SIM = preload("res://sim.gd")
const SURV = preload("res://survival_layer.gd")
const HABITAT = preload("res://pcg_habitat.gd")
const SCEN = preload("res://scenario_library.gd")
const FACTORY = preload("res://resident_factory.gd")
var failures: Array = []
func check(ok: bool, name: String) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok: failures.append(name)
func _initialize() -> void:
	var seed := 20261118
	var scenario: Dictionary = SCEN.by_id("intake_standard")
	var habitat = HABITAT.new()
	check(habitat.setup(seed), "habitat ready")
	var factory = FACTORY.new()
	factory.setup(seed)
	var roster: Array = factory.make_roster(SCEN.resident_count(scenario), seed)
	var sim = SIM.new()
	sim._layout_override = habitat
	sim.new_game(seed, roster)
	sim.state["manifest"] = habitat.manifest.duplicate(true)
	var survival = SURV.new()
	survival.setup(seed, habitat.manifest)
	check(survival.apply_starting_supplies(habitat.manifest, SCEN.starting_supplies(scenario)), "scenario resources seeded")
	sim._survival_res = survival
	var actor: Dictionary = sim.state.residents[0]
	var rid := str(actor.id)
	var galley_zone := sim.station_zone("galley")
	var cook_rows: Array = sim.station_recipes(rid, galley_zone, "galley")
	var cook: Dictionary = {}
	for row in cook_rows:
		if str(row.id) == "cook_meal": cook = row
	check(not cook.is_empty() and bool(cook.get("ok", false)), "cook work order preview uses raw food stacks")
	var before: Dictionary = survival.stocks_actual()
	var cooked: Dictionary = sim.craft_at("cook_meal", rid, galley_zone, "galley")
	var after_cook: Dictionary = survival.stocks_actual()
	check(bool(cooked.ok), "cook work order succeeds")
	check(int(after_cook.get("raw_food",0)) == int(before.get("raw_food",0))-1, "cook consumes actual raw food")
	check(int(after_cook.get("food",0)) == int(before.get("food",0))+1, "cook creates ready food once")
	var purifier_zone := sim.station_zone("purifier")
	var water_rows: Array = sim.station_recipes(rid, purifier_zone, "purifier")
	var water_recipe: Dictionary = {}
	for row in water_rows:
		if str(row.id) == "purify_water": water_recipe = row
	check(not water_recipe.is_empty() and bool(water_recipe.get("ok", false)), "purifier preview uses untreated water and filter")
	before = survival.stocks_actual()
	var purified: Dictionary = sim.craft_at("purify_water", rid, purifier_zone, "purifier")
	after_cook = survival.stocks_actual()
	check(bool(purified.ok), "purifier work order succeeds")
	check(int(after_cook.get("water_untreated",0)) == int(before.get("water_untreated",0))-1, "purifier consumes source water")
	check(int(after_cook.get("filter",0)) == int(before.get("filter",0))-1, "purifier consumes filter")
	check(int(after_cook.get("water",0)) == int(before.get("water",0))+2, "purifier produces potable water once")
	check(sim.state.stock == {"food": int(after_cook.get("food",0))+int(after_cook.get("processed_food",0)), "processed_food":int(after_cook.get("processed_food",0)), "water":int(after_cook.get("water",0)), "water_untreated":int(after_cook.get("water_untreated",0)), "parts":int(after_cook.get("parts",0)), "filter":int(after_cook.get("filter",0)), "tool":int(after_cook.get("tool",0)), "raw_food":int(after_cook.get("raw_food",0))}, "sim stock snapshot synced after direct facility jobs")
	print("STACK BENCH SUMMARY | failures=%d" % failures.size())
	quit(0 if failures.is_empty() else 1)
