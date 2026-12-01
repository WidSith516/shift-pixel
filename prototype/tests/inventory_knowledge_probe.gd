extends SceneTree
const RES = preload("res://resource_system.gd")
const PANEL = preload("res://inventory_panel.gd")
const SIM = preload("res://sim.gd")
const SURVIVAL = preload("res://survival_layer.gd")
var failures: Array = []
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures.append(label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var res = RES.new()
	res.setup(77)
	res.add_units("food", 3, "room_a")
	res.add_units("water", 4, "room_a")
	res.stacks.append({"id":"secret", "kind":"food", "amount":99, "state":"in_place", "room_id":"secret_room", "registered":false, "hidden":true, "freshness":0.2})
	var panel = PANEL.new()
	panel.setup(res, {"rooms":[]})
	root.add_child(panel)
	await process_frame
	check(panel._summary.text.contains("未核实"), "actual amount marked unverified")
	panel._show_stacks("food")
	check(not panel._detail.text.contains("secret") and not panel._detail.text.contains("99"), "hidden stack not displayed")
	check(panel._detail.text.contains("品质未核实"), "quality not disclosed")
	var sim = SIM.new()
	sim.new_game(77)
	var survival = SURVIVAL.new()
	survival.resource = res
	sim._survival_res = survival
	var before: Dictionary = sim.resource_brief()
	var focus_before: Dictionary = sim.focus_view()
	res.stacks.append({"id":"unregistered", "kind":"water", "amount":500, "state":"in_place", "room_id":"room_a", "registered":false, "hidden":false, "freshness":1.0})
	sim.state.stock["water"] = 504
	var after: Dictionary = sim.resource_brief()
	var focus_after: Dictionary = sim.focus_view()
	check(before == after, "unregistered water does not alter registered brief")
	check(focus_before == focus_after, "unregistered water does not alter focus")
	sim.state.feedback = {"stock_before":{"water":999}, "stock_after":{"water":998}, "stock_delta":{"water":-1}, "player_stock_before":{"water":4}, "player_stock_after":{"water":4}, "player_stock_delta":{"water":0}, "outputs":{"worked":0,"aid":0}, "survival":{"gap":{"water":995}}, "mental":{"avg_trust":7}, "focus":{"next_action":"核查", "metrics":{"avg_trust":7}}}
	var visible: Dictionary = sim.feedback_view()
	check(int(visible.stock_after.water) == 4 and int(visible.stock_delta.water) == 0, "feedback uses registered snapshots")
	check(not visible.survival.has("gap") and not visible.mental.has("avg_trust"), "feedback omits gap and hidden trust")
	check(not visible.focus.metrics.has("avg_trust"), "feedback focus omits hidden trust")
	check(int(sim.state.feedback.stock_after.water) == 998, "projection does not mutate internal feedback")
	print("KNOWLEDGE SUMMARY | failures=%d" % failures.size())
	quit(0 if failures.is_empty() else 1)
