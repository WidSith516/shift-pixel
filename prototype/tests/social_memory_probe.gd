extends SceneTree
## 社交记忆探针：行为→目击→记忆→说法→谣传→舆情。
const SM = preload("res://social_memory.gd")
const FACTORY = preload("res://resident_factory.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
	else:
		failures.append(label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var f = FACTORY.new()
	f.setup(20261108)
	var roster: Array = f.make_roster(8, 20261108)
	# 给几个人防御
	roster[0]["defense_state"] = {"active": {"avoidance": {"intensity": 0.7}}, "accumulators": {}, "history": []}
	roster[1]["defense_state"] = {"active": {"checking": {"intensity": 0.6}}, "accumulators": {}, "history": []}
	roster[2]["defense_state"] = {"active": {"over_help": {"intensity": 0.5}}, "accumulators": {}, "history": []}

	# 房间分配
	var rooms: Array = ["dining_kitchen", "storage", "archive", "corridor"]
	var room_of := {}
	for i in range(roster.size()):
		room_of[str(roster[i].id)] = str(rooms[i % rooms.size()])
	var adjacency := {
		"dining_kitchen": ["corridor"],
		"storage": ["corridor"],
		"archive": ["corridor"],
		"corridor": ["dining_kitchen", "storage", "archive"],
	}

	# 1. 行为定义
	check(SM.OBSERVABLE_ACTS.size() >= 18, "acts_defined:%d" % SM.OBSERVABLE_ACTS.size())
	var with_label := 0
	for k in SM.OBSERVABLE_ACTS:
		if str((SM.OBSERVABLE_ACTS[k] as Dictionary).get("label", "")) != "":
			with_label += 1
	check(with_label == SM.OBSERVABLE_ACTS.size(), "all_acts_labelled")

	# 2. 一个 tick
	var memories := {}
	var models := {}
	var result: Dictionary = SM.social_tick_full(roster, room_of, adjacency, memories, models, 1)
	check(result.has("acts"), "has_acts")
	var acts: Array = result.acts
	check(acts.size() > 0, "acts_happened:%d" % acts.size())
	var act0: Dictionary = acts[0]
	check(act0.has("label") and str(act0.label) != "", "act_has_label")
	check(act0.has("room"), "act_has_room")

	# 3. 目击
	var witnesses: Dictionary = result.witnesses
	check(witnesses.size() > 0, "witnesses_recorded:%d" % witnesses.size())
	var total_witness := 0
	for k in witnesses:
		total_witness += (witnesses[k] as Array).size()
	check(total_witness > 0, "some_witnessed:%d" % total_witness)

	# 4. 记忆
	var mem: Dictionary = result.memories
	check(mem.size() > 0, "memories_created:%d" % mem.size())
	var first_key := str(mem.keys()[0])
	var entries: Array = (mem[first_key] as Dictionary).get("entries", [])
	check(entries.size() > 0, "memory_entries:%d" % entries.size())
	var e0: Dictionary = entries[0]
	check(e0.has("label") and str(e0.label) != "", "memory_has_label")
	check(float(e0.get("accuracy", 0)) > 0.0, "memory_has_accuracy")

	# 5. 说法
	var sayings: Array = result.sayings
	check(sayings.size() > 0, "sayings_generated:%d" % sayings.size())
	if sayings.size() > 0:
		var s0: Dictionary = sayings[0]
		check(str(s0.text) != "", "saying_has_text")
		check(str(s0.distortion) != "", "saying_has_distortion")
		# 说法不能含诊断词
		var banned := ["抑郁","焦虑","障碍","诊断","症状"]
		var found := 0
		for w in banned:
			if str(s0.text).contains(w):
				found += 1
		check(found == 0, "saying_no_diagnosis")

	# 6. 记忆失真
	var mem2: Dictionary = SM.init_memory()
	mem2 = SM.remember(mem2, SM.make_act(roster[0], "leave_room", "corridor", 1), 1)
	var before_acc := float((mem2.entries as Array)[0].accuracy)
	for i in range(10):
		mem2 = SM.age_memory(mem2, 1)
	var after_acc := float((mem2.entries as Array)[0].accuracy)
	check(after_acc < before_acc, "memory_decays:%.2f->%.2f" % [before_acc, after_acc])
	check(after_acc >= 0.3, "memory_floor:%.2f" % after_acc)

	# 7. 说法随准确度变形
	var high := {"accuracy": 0.95, "label": "走出去", "who_name": "甲", "room": "corridor", "tick": 1, "act_id": "x"}
	var low := {"accuracy": 0.35, "label": "走出去", "who_name": "甲", "room": "corridor", "tick": 1, "act_id": "x"}
	var s_high: Dictionary = SM.memory_to_saying(high, roster[1])
	var s_low: Dictionary = SM.memory_to_saying(low, roster[1])
	check(str(s_high.distortion) == "none", "high_accuracy_none:%s" % str(s_high.distortion))
	check(str(s_low.distortion) == "alarmist", "low_accuracy_alarmist:%s" % str(s_low.distortion))
	check(str(s_high.text) != str(s_low.text), "distortion_changes_text")

	# 8. 谣传合并
	var many: Array = []
	for i in range(4):
		many.append({"id": "s%d" % i, "about": "甲", "text": "甲 在走廊 走出去。", "speaker": "p%d" % i,
			"accuracy": 0.8, "tick": 1})
	var rumors: Array = SM.merge_sayings(many)
	check(rumors.size() == 1, "sayings_merged:%d" % rumors.size())
	if rumors.size() > 0:
		var r0: Dictionary = rumors[0]
		check(int(r0.count) == 4, "rumor_count:%d" % int(r0.count))
		check(float(r0.accuracy) < 0.8, "rumor_less_accurate:%.2f" % float(r0.accuracy))
		check(str(r0.state) == "rumor", "rumor_state")

	# 9. 舆情
	var po: Array = SM.to_public_opinion(rumors, 3)
	check(po.size() == 1, "public_opinion:%d" % po.size())
	if po.size() > 0:
		check(float((po[0] as Dictionary).pressure) > 0.0, "opinion_pressure")
		check(str((po[0] as Dictionary).state) == "public_opinion", "opinion_state")

	# 10. 心智模型
	var model: Dictionary = SM.init_mental_model()
	model = SM.update_belief(model, str(roster[0].id), str(roster[0].name), "走出去", false)
	model = SM.update_belief(model, str(roster[0].id), str(roster[0].name), "没接话", false)
	var beh: String = SM.belief_to_behavior(model, str(roster[0].id))
	check(beh in ["cold", "avoids"], "negative_belief_behavior:%s" % beh)
	# 正面
	var model2: Dictionary = SM.init_mental_model()
	for i in range(6):
		model2 = SM.update_belief(model2, "x", "乙", "递东西", true)
	check(SM.belief_to_behavior(model2, "x") == "seeks_out", "positive_belief_seeks_out")

	# 11. 只给可观察
	var obs: Dictionary = SM.observable_at("corridor", acts, sayings, "corridor", adjacency)
	check(obs.has("visible"), "obs_visible")
	check(obs.has("audible"), "obs_audible")
	check(obs.has("sayings"), "obs_sayings")
	check(str(obs.note) != "", "obs_has_note")
	# 不能有数值字段
	var text := JSON.stringify(obs)
	check(not text.contains("tension"), "obs_no_tension_value")
	check(not text.contains("relation_value"), "obs_no_relation_value")

	# 12. 多次 tick 累积
	var mem3 := {}
	var models3 := {}
	for t in range(2, 8):
		var r: Dictionary = SM.social_tick_full(roster, room_of, adjacency, mem3, models3, t)
		mem3 = r.memories
		models3 = r.models
	check(mem3.size() > 0, "multi_tick_memories:%d" % mem3.size())
	check(models3.size() > 0, "multi_tick_models:%d" % models3.size())
	var total_entries := 0
	for k in mem3:
		total_entries += ((mem3[k] as Dictionary).get("entries", []) as Array).size()
	check(total_entries > 5, "memory_accumulates:%d" % total_entries)

	print("SM_SUMMARY_JSON ", JSON.stringify({
		"acts": acts.size(),
		"memories": mem.size(),
		"sayings": sayings.size(),
		"rumors": rumors.size(),
		"opinions": po.size(),
		"multi_tick_entries": total_entries,
	}))
	print("SM SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("SM FAILS | ", JSON.stringify(failures.slice(0, 6)))
	quit(0 if failures.is_empty() else 1)