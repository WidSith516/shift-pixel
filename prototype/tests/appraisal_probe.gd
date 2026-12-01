extends SceneTree
## appraisal_probe — 环境 → 评价 → 状态 → 目标 → 信息迷雾
##   ① 六维评价都在 0..1
##   ② 病类放大：警觉簇对威胁更敏感
##   ③ 防御折扣：否认压低威胁与羞耻
##   ④ 状态增量方向正确：不公→anger↑，不可控→despair↑，认同缺失→meaning↓
##   ⑤ 目标：长期 + 本节两层，本节随最强轴变化
##   ⑥ 阈值：越界触发，正常不触发
##   ⑦ 迷雾：了解度不够时目标不可见，且给模糊提示

const AP = preload("res://npc_appraisal.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("AP PASS | ", label)
	else:
		failures.append(label)
		printerr("AP FAIL | ", label)

func _env_bad() -> Dictionary:
	return {"pollution": 62, "reliability": 22, "water": 1, "food": 3,
		"crowd": 3, "recent_death": false, "overruled": true}

func _env_ok() -> Dictionary:
	return {"pollution": 10, "reliability": 90, "water": 9, "food": 9,
		"crowd": 1, "recent_death": false, "overruled": false}

func _initialize() -> void:
	# ① 六维在范围内
	var ap: Dictionary = AP.evaluate(_env_bad(), "avoidance", [])
	for k in ["threat", "loss", "injustice", "control", "shame", "recognition"]:
		check(ap.has(k), "dim_%s" % k)
		check(float(ap[k]) >= 0.0 and float(ap[k]) <= 1.0, "dim_range_%s" % k)

	# ② 病类放大
	var alert_ap: Dictionary = AP.evaluate(_env_bad(), "alert", [])
	check(float(alert_ap["threat"]) > float(ap["threat"]), "alert_amplifies_threat")
	var comp_ap: Dictionary = AP.evaluate(_env_bad(), "compulsion", [])
	check(float(comp_ap["control"]) > float(ap["control"]), "compulsion_amplifies_control")

	# ③ 防御折扣
	var deny_ap: Dictionary = AP.evaluate(_env_bad(), "alert", ["denial"])
	check(float(deny_ap["threat"]) < float(alert_ap["threat"]), "denial_damps_threat")

	# ④ 增量方向
	var d: Dictionary = AP.deltas(ap)
	check(int(d["anger"]) > 0, "injustice_raises_anger:%d" % int(d["anger"]))
	check(int(d["trust"]) < 0, "shame_lowers_trust:%d" % int(d["trust"]))
	check(int(d["despair"]) > 0, "loss_raises_despair:%d" % int(d["despair"]))
	check(int(d["meaning"]) <= 0, "recognition_lowers_meaning:%d" % int(d["meaning"]))
	var d_ok: Dictionary = AP.deltas(AP.evaluate(_env_ok(), "avoidance", []))
	check(int(d_ok["anger"]) <= int(d["anger"]), "calm_env_less_anger")

	# ⑤ 目标两层
	var g: Dictionary = AP.rewrite_goal("avoidance", ap, "a")
	check(g.has("long") and g.has("current") and g.has("axis"), "goal_shape")
	check(str(g["long"]) == "别被点到名字", "long_goal_per_cluster")
	check(str(g["axis"]) == AP.dominant_axis(ap), "axis_is_dominant")
	var g2: Dictionary = AP.rewrite_goal("avoidance", ap, "b")
	check(str(g2["current"]) != "" or str(g["current"]) != "", "current_goal_present")
	var seen := {}
	for s in ["a", "b", "c", "d", "e", "f"]:
		seen[str(AP.rewrite_goal("avoidance", ap, s)["current"])] = true
	check(seen.size() >= 2, "current_goal_varies:%d" % seen.size())

	# ⑥ 阈值
	check(AP.should_trigger(_env_bad()), "trigger_on_bad_env")
	check(not AP.should_trigger(_env_ok()), "no_trigger_on_calm_env")
	var edge := {"pollution": 55, "reliability": 90, "water": 9, "food": 9, "crowd": 1}
	check(AP.should_trigger(edge), "trigger_at_pollution_threshold")

	# ⑦ 迷雾
	var low: Dictionary = AP.reveal({"shadow": 0.0}, 0.1)
	check(not bool(low["goal_visible"]), "fog_hides_goal_at_low_understanding")
	check(str(low["hint"]) != "", "fog_gives_vague_hint")
	var high: Dictionary = AP.reveal({"shadow": 0.0}, 0.8)
	check(bool(high["goal_visible"]), "fog_reveals_after_talking")
	check(bool(high["long_visible"]), "fog_reveals_long_goal")

	print("AP SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("AP FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)
