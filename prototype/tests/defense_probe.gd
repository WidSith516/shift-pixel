extends SceneTree
## 防御机制系统探针：18 种防御、参数驱动、事件累积、行为谱、作用对象。
const DEF = preload("res://defense_engine.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
	else:
		failures.append(label)
		printerr("DEF FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var e = DEF.new()
	e.setup()

	# 1. 18 种防御全部加载
	check(e.all_ids().size() >= 18, "defenses_loaded:%d" % e.all_ids().size())

	# 2. 每种防御都有完整字段
	var missing := 0
	for id in e.all_ids():
		var d: Dictionary = e.get_defense(str(id))
		for key in ["label", "definition", "observable", "protects", "target", "triggers", "cost", "when_named", "params"]:
			if not d.has(key) or (d[key] is Array and (d[key] as Array).is_empty()):
				missing += 1
				printerr("  missing %s.%s" % [id, key])
	check(missing == 0, "all_fields_complete:missing=%d" % missing)

	# 3. 每种都有作用对象类型，且类型合法
	var bad_target := 0
	for id in e.all_ids():
		var t := str(e.get_defense(str(id)).get("target", ""))
		if not (e.target_types as Dictionary).has(t):
			bad_target += 1
			printerr("  bad target %s=%s" % [id, t])
	check(bad_target == 0, "all_targets_valid")

	# 4. 每种都有 params 的 6 个数值键
	var bad_params := 0
	for id in e.all_ids():
		var p: Dictionary = e.get_defense(str(id)).get("params", {})
		for key in ["threshold", "intensity", "duration_segments", "relation_impact", "relief", "escalation"]:
			if not p.has(key):
				bad_params += 1
	check(bad_params == 0, "all_params_complete")

	# 5. 参数在合理范围
	var out_of_range := 0
	for id in e.all_ids():
		var p: Dictionary = e.get_defense(str(id)).get("params", {})
		if float(p.intensity) < 0.0 or float(p.intensity) > 1.0:
			out_of_range += 1
		if int(p.duration_segments) < 1 or int(p.duration_segments) > 8:
			out_of_range += 1
		if float(p.escalation) < 1.0:
			out_of_range += 1
	check(out_of_range == 0, "params_in_range")

	# 6. 触发：反复喂同类事件，达到阈值后进入激活
	var st: Dictionary = DEF.init_state()
	var seg := 0
	var triggered_total := 0
	for i in range(2):
		var t: Array = e.feed_event(st, ["被问感受"], {"segment": seg, "intensity": 1.0})
		triggered_total += t.size()
	check(triggered_total == 0, "below_threshold_not_triggered")
	# 第三次（threshold=3）
	var t3: Array = e.feed_event(st, ["被问感受"], {"segment": seg, "intensity": 1.0})
	check(t3.size() > 0, "threshold_triggers:%s" % str(t3))
	check(not (st.active as Dictionary).is_empty(), "has_active_defense")

	# 7. 活跃防御有完整信息
	var act: Array = e.active_list(st)
	check(act.size() > 0, "active_list:%d" % act.size())
	if act.size() > 0:
		var a: Dictionary = act[0]
		check(str(a.label) != "", "active_has_label")
		check(not (a.observable as Array).is_empty(), "active_has_observable")
		check(str(a.cost) != "", "active_has_cost")
		check(str(a.target_label) != "", "active_has_target")

	# 8. tick 会消耗剩余段数
	var rem_before := int((st.active as Dictionary).values()[0].remaining)
	DEF.tick(st)
	var rem_after := int((st.active as Dictionary).values()[0].remaining)
	check(rem_after < rem_before, "tick_decrements:%d->%d" % [rem_before, rem_after])

	# 9. 被点破会放大强度
	var before_i := float((st.active as Dictionary).values()[0].intensity)
	var conf: Dictionary = e.confront(st, str(act[0].id))
	check(bool(conf.ok), "confront_ok")
	check(float(conf.intensity) > before_i, "confront_escalates:%.2f->%.2f" % [before_i, float(conf.intensity)])
	check(str(conf.reaction) != "", "confront_has_reaction")

	# 10. 防御影响产出与关系
	var out_imp: float = e.output_impact(st)
	check(out_imp < 1.0, "output_penalized:%.2f" % out_imp)
	var rel: float = e.relation_impact(st)
	check(absf(rel) > 0.0, "relation_affected:%.2f" % rel)

	# 11. 行为谱记录与摘要
	var spec: Dictionary = DEF.init_behavior_spectrum()
	DEF.record_behavior(spec, "intellectualizing", 0.5, 1)
	DEF.record_behavior(spec, "intellectualizing", 0.7, 2)
	DEF.record_behavior(spec, "intellectualizing", 0.6, 3)
	DEF.record_behavior(spec, "avoidance", 0.4, 3)
	var summary: Array = e.spectrum_summary(spec)
	check(summary.size() == 2, "spectrum_kinds:%d" % summary.size())
	check(int(summary[0].count) == 3, "spectrum_count:%d" % int(summary[0].count))
	check(str(summary[0].label) != "", "spectrum_has_label")
	check(float(summary[0].avg_intensity) > 0.0, "spectrum_has_avg")

	# 12. 可见层：0 次 = 层0
	var empty := DEF.init_behavior_spectrum()
	var v0: Dictionary = e.visible_layer(empty, empty)
	check(int(v0.layer) == 0, "layer0_empty")

	# 13. 一种行为 3 次 = 层2
	var spec2: Dictionary = DEF.init_behavior_spectrum()
	for i in range(3):
		DEF.record_behavior(spec2, "avoidance", 0.5, i)
	var v2: Dictionary = e.visible_layer(st, spec2)
	check(int(v2.layer) == 2, "layer2_repeated:%d" % int(v2.layer))

	# 14. 两种行为各 3 次 = 层3
	var spec3: Dictionary = DEF.init_behavior_spectrum()
	for i in range(3):
		DEF.record_behavior(spec3, "avoidance", 0.5, i)
		DEF.record_behavior(spec3, "numbing", 0.5, i)
	var v3: Dictionary = e.visible_layer(st, spec3)
	check(int(v3.layer) == 3, "layer3_pattern:%d" % int(v3.layer))

	# 15. 诊断词不出现
	var text := JSON.stringify(act)
	var banned := ["抑郁", "焦虑", "障碍", "诊断", "症状", "创伤后应激"]
	var found := 0
	for b in banned:
		if text.contains(b):
			found += 1
	check(found == 0, "no_diagnosis_words")

	print("DEF_SUMMARY_JSON ", JSON.stringify({
		"defenses": e.all_ids().size(),
		"target_types": (e.target_types as Dictionary).size(),
		"sample_active": act[0].label if act.size() > 0 else "",
	}))
	print("DEF SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)