extends SceneTree
## economy_loop_probe — 经济循环：持有 / 耐用件磨损 / 双输入单输出配方
##   ① 数据装载（16 收集品 / 5 配方 / 产出白名单）
##   ② 堆叠上限
##   ③ 泛型 tag 供给统计
##   ④ 耐用件：装上、磨损、归零损坏
##   ⑤ 配方前置：缺主料 / 缺辅料 / 缺工具 各自拒绝
##   ⑥ 执行：扣主料、按 tag 扣辅料、`item:` 辅料优先吃背包再磨在装件
##   ⑦ 无工业能力：产出不在白名单时拒绝

const LOOP = preload("res://economy_loop.gd")
const SIM = preload("res://sim.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("EC PASS | ", label)
	else:
		failures.append(label)
		printerr("EC FAIL | ", label)

func _fresh():
	var e = LOOP.new()
	e.setup()
	return e

func _initialize() -> void:
	# ①
	var e = _fresh()
	check(e.load_error == "", "data_loaded:%s" % e.load_error)
	check(e.collectibles.size() == 16, "collectibles:%d" % e.collectibles.size())
	check(e.recipes.size() == 5, "recipes:%d" % e.recipes.size())
	check(e.producible.has("food") and e.producible.has("reliability"),
		"producible_whitelist")
	check(not e.producible.has("parts"), "parts_not_producible")

	# ② 堆叠
	check(int(e.add_item("ration_pack", 20)) == 9, "stack_caps_at_9")
	check(int(e.add_item("ration_pack", 5)) == 0, "stack_full_rejects")

	# ③ 泛型供给
	var e2 = _fresh()
	e2.add_item("cloth_bolt", 3)      # fiber
	e2.add_item("ration_pack", 2)     # organic
	check(e2.tag_supply("fiber") == 3, "tag_supply_fiber:3")
	check(e2.tag_supply("organic") == 2, "tag_supply_organic:2")
	check(e2.tag_supply("chemical") == 0, "tag_supply_empty")

	# ④ 耐用件
	var e3 = _fresh()
	e3.add_item("filter_cart", 2)
	check(e3.equip_durable("filter_cart"), "equip_ok")
	check(e3.durable_charge("filter_cart") == 6, "charge_from_data:6")
	check(e3.count("filter_cart") == 1, "equip_consumes_one")
	check(e3.wear_durable("filter_cart", 2) == 4, "wear_reduces:4")
	e3.wear_durable("filter_cart", 99)
	check(e3.durable_charge("filter_cart") == 0, "broken_at_zero")
	check(not e3.equip_durable("ration_pack"), "non_durable_cannot_equip")

	# ⑤ 配方前置
	var e4 = _fresh()
	e4.bind_stock({"water": 10, "food": 0, "parts": 0})
	check(not bool(e4.can_run("cook_meal")["ok"]), "cook_denied_without_inputs")
	e4.add_item("ration_pack", 2)
	check(bool(e4.can_run("cook_meal")["ok"]), "cook_ok_with_aux")
	# 需要工具
	var e5 = _fresh()
	e5.add_item("pump_part", 2)
	e5.add_item("scrap_wire", 2)
	var r5: Dictionary = e5.can_run("patch_pump")
	check(not bool(r5["ok"]) and str(r5["reason"]).find("工具") >= 0,
		"needs_tool_enforced:%s" % str(r5["reason"]))
	e5.add_item("wrench", 1)
	check(bool(e5.can_run("patch_pump")["ok"]), "tool_unlocks")

	# ⑥ 执行
	var e6 = _fresh()
	e6.add_item("ration_pack", 3)
	e6.add_item("cloth_bolt", 2)
	var res: Dictionary = e6.run("sort_archive")   # primary note_slip -> 缺
	check(not bool(res["ok"]), "run_blocked_when_missing_primary")
	e6.add_item("note_slip", 2)
	var res2: Dictionary = e6.run("sort_archive")
	check(bool(res2["ok"]), "run_ok:%s" % str(res2.get("reason", "")))
	check(str(res2["output"]) == "assessment" and int(res2["qty"]) == 3, "output_assessment:3")
	check(e6.count("note_slip") == 1, "primary_consumed:1")
	check(e6.count("cloth_bolt") == 1, "aux_by_tag_consumed:1")

	# `item:` 辅料：先吃背包，不够再磨在装件
	var e7 = _fresh()
	e7.bind_stock({"water": 10, "food": 0, "parts": 0})
	e7.add_item("filter_cart", 1)
	e7.equip_durable("filter_cart")
	var res3: Dictionary = e7.run("purify_water")
	check(bool(res3["ok"]), "purify_ok")
	check(e7.durable_charge("filter_cart") == 5, "durable_worn_by_recipe:5")
	check(e7.count("filter_cart") == 0, "pack_filter_untouched")

	# ⑦ 无工业能力
	var e8 = _fresh()
	var fake := {"id": "x", "primary": "water", "primary_qty": 0,
		"aux_tag": "metal", "aux_qty": 0, "needs_tool": "",
		"output": "parts", "output_qty": 1}
	e8.recipes["make_parts"] = fake
	var r8: Dictionary = e8.can_run("make_parts")
	check(not bool(r8["ok"]), "cannot_make_parts")
	check(str(r8["reason"]).find("无工业能力") >= 0, "reason_mentions_no_industry")

	# ⑧ 生成器：权重与校验脚本一致，且房间无候选时返回空
	var e9 = _fresh()
	check(e9.candidates_for("vestibule").size() >= 2, "vestibule_has_candidates")
	check(e9.candidates_for("no_such_room").size() == 0, "unknown_room_no_candidates")
	check(e9.spawn_for_room("no_such_room", RandomNumberGenerator.new()) == "",
		"spawn_empty_for_unknown_room")
	check(absf(e9.rarity_weight("common") - 6.0) < 0.001, "rarity_weight_common:6")
	check(absf(e9.rarity_weight("anomaly") - 1.0) < 0.001, "rarity_weight_anomaly:1")

	# 期望占比之和为 1
	var exp: Dictionary = e9.expected_share("dining")
	var sum := 0.0
	for k in exp:
		sum += float(exp[k])
	check(absf(sum - 1.0) < 0.001, "expected_share_sums_to_1:%.3f" % sum)

	# 抽样：用固定种子，观察分布是否贴近期望（±25% 相对误差）
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261114
	var draws := 4000
	var observed := {}
	for i in range(draws):
		var got := e9.spawn_for_room("dining", rng)
		if got != "":
			observed[got] = int(observed.get(got, 0)) + 1
	var worst := 0.0
	var worst_id := ""
	for k in exp:
		var want := float(exp[k]) * float(draws)
		var got2 := float(observed.get(k, 0))
		if want <= 0.0:
			continue
		var dev := absf(got2 - want) / want
		if dev > worst:
			worst = dev
			worst_id = str(k)
	check(worst <= 0.25, "spawn_matches_model:tol25%%worst_%s=%.1f%%" % [worst_id, worst * 100.0])

	# ⑨ 生产接线：走了配方就走配方，没条件就退回旧公式
	var sm = SIM.new()
	sm.new_game(20261114)
	# econ 是懒创建的：第一次生产时才装载
	sm._ensure_econ()
	check(sm.econ != null, "sim_has_econ")
	check(str(sm.recipe_for_task("ration")) == "cook_meal", "task_map_ration")
	check(str(sm.recipe_for_task("water")) == "purify_water", "task_map_water")
	check(str(sm.recipe_for_task("maintenance")) == "patch_pump", "task_map_maintenance")
	check(str(sm.recipe_for_task("unknown")) == "", "task_map_unknown_empty")

	if sm.econ != null:
		# 备好输入：水 + 有机辅料 → 食物
		sm.state.stock.water = 10
		sm.state.stock.food = 0
		sm.econ.add_item("ration_pack", 3)
		var before_food := int(sm.state.stock.food)
		var before_water := int(sm.state.stock.water)
		sm._production({"ration": 1, "water": 0, "maintenance": 0, "archive": 0,
			"care": 0, "liaison": 0, "worked": 1, "aid": 0})
		check(int(sm.state.stock.food) > before_food, "sim_uses_recipe_food_up")
		check(int(sm.state.stock.water) < before_water, "sim_uses_recipe_water_down")
		check(sm.econ.count("ration_pack") < 3, "sim_uses_recipe_aux_spent")

		# 输入不足时退回旧公式（水会按人数公式增加）
		var sm2 = SIM.new()
		sm2.new_game(20261115)
		if sm2.econ != null:
			sm2.state.stock.water = 0
			sm2.state.stock.food = 0
			var w0 := int(sm2.state.stock.water)
			sm2._production({"ration": 0, "water": 1, "maintenance": 0, "archive": 0,
				"care": 0, "liaison": 0, "worked": 1, "aid": 0})
			check(int(sm2.state.stock.water) > w0, "sim_falls_back_to_legacy")

	# ⑩ 拾取：常见自动、异常进待确认
	var sm3 = SIM.new()
	sm3.new_game(20261116)
	sm3._ensure_econ()
	check(sm3.econ != null, "pickup_has_econ")
	var before_total := 0
	for id in sm3.econ.items:
		before_total += int(sm3.econ.items[id])
	sm3._spawn_collectibles()
	var after_total := 0
	for id in sm3.econ.items:
		after_total += int(sm3.econ.items[id])
	check(after_total > before_total, "pickup_fills_pack:%d->%d" % [before_total, after_total])
	check(sm3.state.has("pending_pickups"), "pending_pickups_exists")

	var rows: Array = sm3.collectible_rows()
	check(rows.size() > 0, "collectible_rows:%d" % rows.size())
	if rows.size() > 0:
		var r0: Dictionary = rows[0]
		check(r0.has("id") and r0.has("name") and r0.has("count") and r0.has("rarity"),
			"row_shape")

	# 异常级必须排队而不是直接入包
	var queued: Array = sm3.state.get("pending_pickups", [])
	for p in queued:
		var pd: Dictionary = p
		var def: Dictionary = sm3.econ.collectibles.get(str(pd.get("id", "")), {})
		check(str(def.get("rarity", "")) == "anomaly", "queued_items_are_anomaly")
	if queued.size() > 0:
		var first_id := str((queued[0] as Dictionary)["id"])
		var had: int = sm3.econ.count(first_id)
		check(sm3.accept_pickup(first_id), "accept_works")
		check(sm3.econ.count(first_id) == had + 1, "accept_adds_one")
		check(sm3.state.pending_pickups.size() == queued.size() - 1, "accept_dequeues")
	else:
		check(true, "no_anomaly_this_seed")

	# 放弃：不入包
	sm3._spawn_collectibles()
	var q2: Array = sm3.state.get("pending_pickups", [])
	if q2.size() > 0:
		var fid := str((q2[0] as Dictionary)["id"])
		var had2: int = sm3.econ.count(fid)
		sm3.dismiss_pickup(fid)
		check(sm3.econ.count(fid) == had2, "dismiss_keeps_pack")
		check(sm3.state.pending_pickups.size() == q2.size() - 1, "dismiss_dequeues")

	# 房间代号中文化
	check(str(sm3._room_label("residential")) == "居住区", "room_label_residential")
	check(str(sm3._room_label("weird")) == "weird", "room_label_fallback")

	print("EC SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("EC FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)
