extends SceneTree
## 经济/生存/经营链路探针：三条链路是否真的咬合。
const ESM = preload("res://economy_survival_management.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("ESM PASS | ", label)
	else:
		failures.append(label)
		printerr("ESM FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	# ── 经济 ──
	check(ESM.ECON_CATEGORIES.size() == 4, "econ_categories:4")
	check(ESM.RECIPES.size() == 4, "recipes:4")

	# 加工：技能不够被拒
	var low_skill := {"ration": {"proficiency": 5.0}}
	var r1: Dictionary = ESM.craft("cook_meal", low_skill, {"raw_food": 10})
	check(not bool(r1.get("ok", true)), "low_skill_rejected:%s" % str(r1.get("reason", "")))

	# 加工：技能够则成功
	var ok_skill := {"ration": {"proficiency": 60.0}}
	var r2: Dictionary = ESM.craft("cook_meal", ok_skill, {"raw_food": 10})
	check(bool(r2.get("ok", false)), "craft_succeeds")
	check((r2.output as Dictionary).has("processed_food"), "craft_output")
	check(float(r2.yield_rate) > 0.8, "high_skill_good_yield:%.2f" % float(r2.yield_rate))

	# 加工：材料不够被拒
	var r3: Dictionary = ESM.craft("repair_tool", {"maintenance": {"proficiency": 50.0}}, {"parts": 0})
	check(not bool(r3.get("ok", true)), "insufficient_rejected")

	# 消耗
	var cons: Dictionary = ESM.consume_segment(8, {"food": 20, "water": 5, "filter": 2})
	check(int(cons.consumed.food) == 8, "consume_food_8")
	check(int(cons.shortfall.water) > 0, "water_shortfall:%d" % int(cons.shortfall.water))

	# 跑道
	var rw: Dictionary = ESM.runway({"food": 24, "water": 16, "filter": 4}, 8)
	check(int(rw.food) == 3, "runway_food_3:%d" % int(rw.food))

	# ── 生存 ──
	var need_good: Dictionary = ESM.need_satisfaction({}, {"food": 20, "water": 20},
		{"rest_hours": 2.0, "shelter": 1.0, "predictability": 1.0, "contact": 1.0, "recognition": 1.0})
	check(float(need_good.overall) > 0.8, "good_satisfaction:%.2f" % float(need_good.overall))
	check(not bool(need_good.critical), "not_critical")

	var need_bad: Dictionary = ESM.need_satisfaction({}, {"food": 0, "water": 0},
		{"rest_hours": 0.0, "shelter": 0.3, "predictability": 0.2, "contact": 0.1, "recognition": 0.1})
	check(float(need_bad.overall) < 0.3, "bad_satisfaction:%.2f" % float(need_bad.overall))
	check(bool(need_bad.critical), "is_critical")

	# 需求层级齐全
	check((need_good.tiers as Array).size() == 4, "four_tiers")

	# 压力 → 防御加成
	var boost_good: float = ESM.stress_to_defense_boost(need_good)
	var boost_bad: float = ESM.stress_to_defense_boost(need_bad)
	check(boost_good < 0.2, "good_boost_low:%.2f" % boost_good)
	check(boost_bad > 0.7, "bad_boost_high:%.2f" % boost_bad)

	# ── 经营 ──
	check(ESM.KPI_DEFS.size() == 5, "five_kpis")
	var eval_good: Dictionary = ESM.evaluate_segment({
		"survival_rate": 1.0, "stock_health": 1.0, "output": 1.0,
		"cooperation": 1.0, "traceability": 1.0})
	check(float(eval_good.score) >= 0.95, "good_score:%.2f" % float(eval_good.score))
	check(str(eval_good.grade) == "达标", "good_grade")

	var eval_bad: Dictionary = ESM.evaluate_segment({
		"survival_rate": 0.1, "stock_health": 0.1, "output": 0.1,
		"cooperation": 0.1, "traceability": 0.1})
	check(float(eval_bad.score) < 0.3, "bad_score:%.2f" % float(eval_bad.score))
	check(str(eval_bad.grade) == "失守", "bad_grade")

	# ── 三链路咬合 ──
	# 好状态：库存足、协作好
	var good_state := {
		"stock": {"food": 40, "water": 40, "filter": 10, "parts": 20, "tool": 10},
		"population": 8, "rest_hours": 2.0, "avg_skill": 65.0,
		"cooperation_quality": 0.85, "traceability": 0.95,
	}
	var good_sim: Dictionary = ESM.simulate_segment(good_state)
	check(bool(good_sim.ok), "good_sim_ok")
	check(float(good_sim.chain.cooperation.effective) > 0.7, "good_coop:%.2f" % float(good_sim.chain.cooperation.effective))
	check(str(good_sim.chain.management.grade) in ["达标", "勉强"], "good_grade:%s" % str(good_sim.chain.management.grade))

	# 坏状态：库存空、协作差
	var bad_state := {
		"stock": {"food": 2, "water": 1, "filter": 0, "parts": 0, "tool": 0},
		"population": 8, "rest_hours": 0.2, "avg_skill": 20.0,
		"cooperation_quality": 0.35, "traceability": 0.4,
	}
	var bad_sim: Dictionary = ESM.simulate_segment(bad_state)
	check(bool(bad_sim.ok), "bad_sim_ok")
	check(float(bad_sim.chain.defense.boost) > 0.5, "bad_defense_boost:%.2f" % float(bad_sim.chain.defense.boost))
	check(float(bad_sim.chain.cooperation.effective) < 0.35, "bad_coop:%.2f" % float(bad_sim.chain.cooperation.effective))
	check(str(bad_sim.chain.management.grade) in ["吃紧", "失守"], "bad_grade:%s" % str(bad_sim.chain.management.grade))

	# 负反馈环被描述出来
	check((bad_sim.feedback_loop as Array).size() >= 2, "loop_described:%d" % (bad_sim.feedback_loop as Array).size())
	check((good_sim.feedback_loop as Array).size() >= 1, "good_loop_described")

	# 关键：坏状态下的协作效率必须低于好状态
	check(float(bad_sim.chain.cooperation.effective) < float(good_sim.chain.cooperation.effective),
		"bad_worse_than_good:%.2f<%.2f" % [float(bad_sim.chain.cooperation.effective), float(good_sim.chain.cooperation.effective)])

	# 关键：坏状态下的产出必须低于好状态
	check(float(bad_sim.chain.output.ratio) < float(good_sim.chain.output.ratio),
		"bad_output_lower:%.2f<%.2f" % [float(bad_sim.chain.output.ratio), float(good_sim.chain.output.ratio)])

	print("ESM_SUMMARY_JSON ", JSON.stringify({
		"good": {"coop": good_sim.chain.cooperation.effective, "output": good_sim.chain.output.ratio, "grade": good_sim.chain.management.grade},
		"bad": {"coop": bad_sim.chain.cooperation.effective, "output": bad_sim.chain.output.ratio, "grade": bad_sim.chain.management.grade},
		"bad_loop": bad_sim.feedback_loop,
	}))
	print("ESM SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)