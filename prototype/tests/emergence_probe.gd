extends SceneTree
## 涌现底座探针：三因子张力、事件生成、并发、堆积恶化、自主社交。
const EM = preload("res://emergence_engine.gd")
const GEN = preload("res://room_graph_generator.gd")
const FACTORY = preload("res://resident_factory.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("EM PASS | ", label)
	else:
		failures.append(label)
		printerr("EM FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var manifest: Dictionary = GEN.new().generate_versioned(20261108)
	var room_map: Dictionary = {}
	for r in manifest.get("rooms", []):
		room_map[str(r.id)] = {"floor": int(r.floor), "rect": r.rect}
	var f = FACTORY.new()
	f.setup(20261108)
	var roster: Array = f.make_roster(8, 20261108)
	# 给每人分配房间
	var room_ids: Array = room_map.keys()
	for i in range(roster.size()):
		roster[i]["current_room"] = str(room_ids[i % room_ids.size()])

	# 关系矩阵
	var relations := {}
	for p in roster:
		relations[str(p.id)] = {}
		for q in roster:
			if str(p.id) != str(q.id):
				relations[str(p.id)][str(q.id)] = 50.0

	var context := {
		"room_map": room_map,
		"relations": relations,
		"stock": {"food": 20, "water": 20, "filter": 5},
		"population": 8,
		"tick": 0,
	}

	# 1. 需求状态
	var ns: Dictionary = EM.need_state(roster[0], context)
	check(ns.size() == 6, "need_state_6_dims:%d" % ns.size())
	check(ns.has("food") and ns.has("water") and ns.has("rest"), "need_key_dims")

	var deficit: float = EM.need_deficit(ns)
	check(deficit >= 0.0 and deficit <= 1.0, "deficit_in_range:%.2f" % deficit)

	# 2. 关系张力
	var rel_low: float = EM.relation_tension(10.0, roster[0], roster[1])
	var rel_high: float = EM.relation_tension(90.0, roster[0], roster[1])
	check(rel_low > rel_high, "low_relation_higher_tension:%.2f>%.2f" % [rel_low, rel_high])

	# 3. 位置邻近
	roster[0]["current_room"] = str(room_ids[0])
	roster[1]["current_room"] = str(room_ids[0])
	var same: float = EM.proximity(roster[0], roster[1], room_map)
	roster[1]["current_room"] = str(room_ids[5])
	var diff: float = EM.proximity(roster[0], roster[1], room_map)
	check(same > diff, "same_room_nearer:%.2f>%.2f" % [same, diff])

	# 4. 三因子：任一为 0 则张力为 0
	roster[1]["current_room"] = ""
	var far_t: Dictionary = EM.pair_tension(roster[0], roster[1], context)
	check(float(far_t.tension) == 0.0, "no_proximity_no_tension:%.2f" % float(far_t.tension))

	# 5. 高张力场景：关系差 + 需求缺 + 同房
	relations[str(roster[0].id)][str(roster[1].id)] = 5.0
	relations[str(roster[1].id)][str(roster[0].id)] = 5.0
	context["relations"] = relations
	context["stock"] = {"food": 1, "water": 1, "filter": 0}
	roster[1]["current_room"] = str(room_ids[0])
	roster[0]["fatigue"] = 85
	roster[1]["fatigue"] = 80
	var hot_t: Dictionary = EM.pair_tension(roster[0], roster[1], context)
	check(float(hot_t.tension) > 0.2, "hot_tension:%.2f" % float(hot_t.tension))
	check(str(hot_t.dominant) != "", "has_dominant:%s" % str(hot_t.dominant))

	# 6. 全楼扫描
	var tensions: Array = EM.scan_tensions(roster, context, 0.15)
	check(tensions.size() >= 0, "scan_runs:%d" % tensions.size())

	# 7. 事件生成
	var ev: Dictionary = EM.tension_to_event(hot_t)
	check(ev.has("text") and str(ev.text) != "", "event_has_text")
	check(ev.has("severity"), "event_has_severity")
	check(ev.has("template"), "event_has_template")
	check(str(ev.state) == "pending", "event_pending")

	# 8. 并发事件
	var concurrent: Array = EM.generate_concurrent(roster, context, 3)
	check(concurrent.size() == 3, "concurrent_3:%d" % concurrent.size())
	var with_text := 0
	for e in concurrent:
		if str(e.get("text", "")) != "":
			with_text += 1
	check(with_text == 3, "all_have_text:%d" % with_text)

	# 9. 堆积恶化
	var aging: Array = [ev.duplicate(true)]
	var sev_before := float(aging[0].severity)
	for i in range(3):
		aging = EM.age_events(aging, 1)
	check(float(aging[0].severity) > sev_before, "severity_grows:%.2f->%.2f" % [sev_before, float(aging[0].severity)])
	check(int(aging[0].age) == 3, "age_counts:%d" % int(aging[0].age))
	# 超过 5 tick 自动解决
	for i in range(3):
		aging = EM.age_events(aging, 1)
	check(str(aging[0].state) == "auto_resolved", "auto_resolved_after_5:%s" % str(aging[0].state))

	# 10. 自主社交
	context["tick"] = 1
	for i in range(roster.size()):
		roster[i]["current_room"] = str(room_ids[0])  # 全部同房
	var social: Array = EM.social_tick(roster, context)
	check(social.size() >= 0, "social_tick_runs:%d" % social.size())
	var with_delta := 0
	for s in social:
		if float(s.get("relation_delta", 0)) != 0.0:
			with_delta += 1
	check(with_delta == social.size(), "social_has_delta")

	# 11. 应用社交结果
	if not social.is_empty():
		var before_rel := float((relations[str(roster[0].id)] as Dictionary).get(str(roster[1].id), 50.0))
		var after: Dictionary = EM.apply_social(relations, social)
		var changed := false
		for e in social:
			var a := str(e.a)
			var b := str(e.b)
			if float((after[a] as Dictionary).get(b, 50.0)) != float((relations[a] as Dictionary).get(b, 50.0)):
				changed = true
		check(changed, "social_changes_relations")

	# 12. 日程
	var room: String = EM.schedule_position(roster[0], 3.0, room_map)
	check(room != "", "schedule_has_room:%s" % room)
	check(room_map.has(room), "schedule_room_valid")

	# 13. 关键：不同条件下张力不同
	var calm_ctx := context.duplicate(true)
	calm_ctx["stock"] = {"food": 100, "water": 100, "filter": 20}
	calm_ctx["relations"] = {}
	for p in roster:
		calm_ctx["relations"][str(p.id)] = {}
		for q in roster:
			if str(p.id) != str(q.id):
				calm_ctx["relations"][str(p.id)][str(q.id)] = 90.0
	for p in roster:
		p["fatigue"] = 20
	var calm_t: Dictionary = EM.pair_tension(roster[0], roster[1], calm_ctx)
	check(float(calm_t.tension) < float(hot_t.tension), "calm_lower_than_hot:%.2f<%.2f" % [float(calm_t.tension), float(hot_t.tension)])

	print("EM_SUMMARY_JSON ", JSON.stringify({
		"hot_tension": hot_t.tension,
		"calm_tension": calm_t.tension,
		"dominant": hot_t.dominant,
		"concurrent": concurrent.size(),
		"social_events": social.size(),
	}))
	print("EM SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)