extends SceneTree
## 协作层探针：防御是否真的阻碍协作、应对是否有效。
const COOP = preload("res://cooperation_layer.gd")
const DEF = preload("res://defense_engine.gd")
const FACTORY = preload("res://resident_factory.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("CO PASS | ", label)
	else:
		failures.append(label)
		printerr("CO FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func _make_person(id: String, name: String, active_defense: String = "", intensity: float = 0.7) -> Dictionary:
	var p := {"id": id, "name": name, "fatigue": 30, "trust": 50}
	var st := DEF.init_state()
	if active_defense != "":
		var active: Dictionary = {}
		active[active_defense] = {"started": 0, "remaining": 3, "intensity": intensity,
			"target_type": "specific_person", "protects": []}
		st["active"] = active
	p["defense_state"] = st
	return p

func run() -> void:
	# 1. 数据完整性：18 种防御都有协作阻碍与应对
	var ov: Array = COOP.overview()
	check(ov.size() >= 18, "overview_18plus:%d" % ov.size())
	var missing_counter := 0
	for e in ov:
		if (e.effective as Array).is_empty():
			missing_counter += 1
		if (e.ineffective as Array).is_empty():
			missing_counter += 1
		if str(e.block_kind) == "":
			missing_counter += 1
	check(missing_counter == 0, "all_have_counter_and_block")

	# 2. 无防御：协作顺畅
	var a := _make_person("p1", "甲")
	var b := _make_person("p2", "乙")
	var clean: Dictionary = COOP.collaborate(a, b, "ration")
	check(bool(clean.success), "clean_success")
	check(float(clean.info_accuracy) > 0.95, "clean_info:%.2f" % float(clean.info_accuracy))
	check(int(clean.extra_rounds) == 0, "clean_no_rounds")
	check((clean.blockers as Array).is_empty(), "clean_no_blockers")

	# 3. 一方有防御：协作受阻
	var a2 := _make_person("p1", "甲", "intellectualizing", 0.8)
	var blocked: Dictionary = COOP.collaborate(a2, b, "ration")
	check(float(blocked.info_accuracy) < float(clean.info_accuracy), "blocked_lower_info:%.2f<%.2f" % [float(blocked.info_accuracy), float(clean.info_accuracy)])
	check((blocked.blockers as Array).size() == 1, "blocked_has_blocker:%d" % (blocked.blockers as Array).size())
	check(int(blocked.extra_rounds) >= 1, "blocked_needs_rounds:%d" % int(blocked.extra_rounds))
	check(bool(blocked.needs_second_talk), "blocked_needs_second_talk")
	var blk: Dictionary = blocked.blockers[0]
	check(str(blk.block_kind) == "只给分析，不给实情", "block_kind_specific:%s" % str(blk.block_kind))
	check(str(blk.detail) != "", "block_has_detail")

	# 4. 双方都有防御：更糟
	var b2 := _make_person("p2", "乙", "splitting", 0.9)
	var both: Dictionary = COOP.collaborate(a2, b2, "ration")
	check(float(both.info_accuracy) < float(blocked.info_accuracy), "both_worse:%.2f<%.2f" % [float(both.info_accuracy), float(blocked.info_accuracy)])
	check((both.blockers as Array).size() == 2, "both_two_blockers:%d" % (both.blockers as Array).size())
	check(float(both.conflict_chance) > float(blocked.conflict_chance), "both_more_conflict")

	# 5. 有效应对：阻碍降低
	var with_counter: Dictionary = COOP.collaborate(a2, b, "ration", "给具体任务")
	check(bool(with_counter.counter_hit), "counter_hit")
	check(float(with_counter.info_accuracy) > float(blocked.info_accuracy), "counter_improves:%.2f>%.2f" % [float(with_counter.info_accuracy), float(blocked.info_accuracy)])
	check(str(with_counter.counter_note) != "", "counter_has_note")

	# 6. 无效应对：阻碍加重
	var with_bad: Dictionary = COOP.collaborate(a2, b, "ration", "追问你现在感觉怎样")
	check(not bool(with_bad.counter_hit), "bad_counter_not_hit")
	check(float(with_bad.info_accuracy) < float(blocked.info_accuracy), "bad_counter_worse:%.2f<%.2f" % [float(with_bad.info_accuracy), float(blocked.info_accuracy)])
	check(str(with_bad.counter_note).contains("加重"), "bad_counter_note")

	# 7. 不同防御有不同阻碍方式
	var types: Dictionary = {}
	for e in ov:
		types[str(e.block_kind)] = true
	check(types.size() >= 15, "distinct_block_kinds:%d" % types.size())

	# 8. 信息失真：想说的 vs 听到的
	var noisy := _make_person("p3", "丙", "numbing", 0.9)
	var msg: Dictionary = COOP.message_distortion(noisy, "这一批零件有三件是坏的，别装上去")
	check(str(msg.intended) != str(msg.heard), "message_distorted")
	check(float(msg.loss) > 0.2, "message_loss:%.2f" % float(msg.loss))
	check(not (msg.notes as Array).is_empty(), "message_has_notes")

	# 9. 每种防御都有推荐应对
	var no_rec := 0
	for e in ov:
		var rec: Dictionary = COOP.recommend_counter(str(e.id))
		if rec.is_empty() or (rec.effective as Array).is_empty():
			no_rec += 1
	check(no_rec == 0, "all_recommendations_exist")

	# 10. 强度影响：同一防御强度越高阻碍越大
	var light := _make_person("p4", "丁", "avoidance", 0.3)
	var heavy := _make_person("p5", "戊", "avoidance", 0.95)
	var r_light: Dictionary = COOP.collaborate(light, b, "archive")
	var r_heavy: Dictionary = COOP.collaborate(heavy, b, "archive")
	check(float(r_heavy.info_accuracy) < float(r_light.info_accuracy), "intensity_matters:%.2f<%.2f" % [float(r_heavy.info_accuracy), float(r_light.info_accuracy)])

	# 11. 真实角色（从工厂生成并触发防御）
	var f = FACTORY.new()
	f.setup(20261108)
	var roster: Array = f.make_roster(4, 20261108)
	var p: Dictionary = roster[0]
	var de = DEF.new()
	de.setup()
	var st: Dictionary = DEF.init_state()
	# 反复喂事件直到触发
	for i in range(6):
		de.feed_event(st, ["被问感受"], {"segment": i, "intensity": 1.0})
	p["defense_state"] = st
	var real: Dictionary = COOP.collaborate(p, roster[1], "care")
	check(bool(real.ok), "real_person_collaborates")
	check((real.blockers as Array).size() > 0, "real_person_has_blocker:%d" % (real.blockers as Array).size())

	print("CO_SUMMARY_JSON ", JSON.stringify({
		"defenses": ov.size(),
		"clean_accuracy": clean.info_accuracy,
		"blocked_accuracy": blocked.info_accuracy,
		"counter_accuracy": with_counter.info_accuracy,
		"distinct_blocks": types.size(),
	}))
	print("CO SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)