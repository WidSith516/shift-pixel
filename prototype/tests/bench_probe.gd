extends SceneTree
## bench_probe — 工作台：同房判定 / 工时消耗 / 前置不足 / 工时用尽
const SIM = preload("res://sim.gd")
var passes := 0
var failures: Array = []
func check(ok: bool, label: String) -> void:
	if ok: passes += 1; print("BN PASS | ", label)
	else: failures.append(label); printerr("BN FAIL | ", label)
func _initialize() -> void:
	var sm = SIM.new()
	sm.new_game(20261118)
	sm._ensure_econ()
	check(sm.econ != null, "econ_ready")
	var rid := "cook_meal"
	var who := ""
	for p in sm.state.residents:
		if not bool(p.get("dead", false)): who = str(p.id); break
	check(who != "", "has_resident")
	# 不同房 → 拒绝
	var r1: Dictionary = sm.craft_at(rid, who, 0, "galley")
	check(not bool(r1["ok"]), "different_room_rejected")
	check(str(r1["reason"]).find("同室") >= 0, "reason_mentions_room")
	# 工序 ↔ 设施 必须对得上
	var rw: Dictionary = sm.craft_at(rid, who, 1, "purifier")
	check(not bool(rw["ok"]), "wrong_station_rejected")
	check(str(rw["reason"]).find("工序") >= 0, "reason_mentions_station")

	# 备料后同房 → 成功
	sm.econ.add_item("ration_pack", 5)
	sm.state.stock["water"] = 20
	var before_food := int(sm.state.stock.get("food", 0))
	var r2: Dictionary = sm.craft_at(rid, who, 1, "galley")
	check(bool(r2["ok"]), "same_room_ok:%s" % str(r2.get("reason","")))
	check(int(sm.state.stock.get("food", 0)) > before_food, "output_applied")
	# 工时被扣
	var p2: Dictionary = {}
	for p in sm.state.residents:
		if str(p.id) == who: p2 = p
	check(int(p2.get("hours_used", 0)) > 0, "hours_consumed:%d" % int(p2.get("hours_used",0)))
	check(int(r2["hours_left"]) < 4, "hours_left_reported:%d" % int(r2["hours_left"]))
	# 工时还够时，清单应列出这道菜（只列可做）
	var list: Array = sm.craftable_at(who, 1, "galley")
	check(list.size() >= 1, "craftable_list:%d" % list.size())
	# 反复做到工尽
	for i in range(6):
		sm.craft_at(rid, who, 1, "galley")
	var r3: Dictionary = sm.craft_at(rid, who, 1, "galley")
	check(not bool(r3["ok"]), "blocked_when_hours_exhausted")
	check(str(r3["reason"]).find("工时") >= 0, "reason_mentions_hours")
	# 异房清单空
	var list2: Array = sm.craftable_at(who, 2, "galley")
	check(list2.is_empty(), "craftable_empty_other_room")
	print("BN SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty(): print("BN FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)
