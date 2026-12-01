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
	sim.new_game(44)
	var resource = RES.new()
	resource.setup(44)
	var survival = SURV.new()
	survival.resource = resource
	sim._survival_res = survival
	var outputs := {"ration":2,"water":2,"maintenance":0}
	sim._production(outputs)
	check(int(resource.actual_totals().get("food", 0)) == 0, "no raw food produces no ration")
	check(int(resource.actual_totals().get("water", 0)) == 0, "no source water or filter produces no clean water")
	resource.add_units("raw_food", 2, "storage")
	resource.add_units("water_untreated", 2, "storage")
	resource.add_units("filter", 1, "storage")
	sim._production(outputs)
	var totals: Dictionary = resource.actual_totals()
	check(int(totals.get("raw_food", 0)) == 0 and int(totals.get("food", 0)) == 2, "food input converted once per completed batch")
	check(int(totals.get("water_untreated", 0)) == 1 and int(totals.get("filter", 0)) == 0 and int(totals.get("water", 0)) == 2, "water batch stops at filter shortage")
	check(int(sim.state.stock.get("food", 0)) == 2 and int(sim.state.stock.get("water", 0)) == 2, "simulation snapshot synced from resource authority")
	var saw_blocked := false
	for report in sim.state.reports:
		if str(report.get("source", "")).contains("未完成"): saw_blocked = true
	check(saw_blocked, "uncompleted batches reported")
	print("STACK PRODUCTION SUMMARY | failures=%d" % failures.size())
	quit(0 if failures.is_empty() else 1)
