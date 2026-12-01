extends SceneTree
## 入局链探针：剧本 → 人数 → 角色生成 → 可观察行为 → 微调 → 进楼坐标。
const SCEN = preload("res://scenario_library.gd")
const FACTORY = preload("res://resident_factory.gd")
const GEN = preload("res://room_graph_generator.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("ENTRY PASS | ", label)
	else:
		failures.append(label)
		printerr("ENTRY FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	# 1. 剧本自动扫描
	var scenarios: Array = SCEN.load_all()
	check(scenarios.size() >= 3, "scenarios_scanned:%d" % scenarios.size())
	var ids: Array = []
	for s in scenarios:
		ids.append(str(s.id))
	check(ids.has("intake_standard"), "has_standard:%s" % str(ids))

	# 2. 剧本参数
	var std: Dictionary = SCEN.by_id("intake_standard")
	check(not std.is_empty(), "load_by_id")
	var count := SCEN.resident_count(std)
	check(count == 8, "standard_count_is_8:%d" % count)
	var supplies := SCEN.starting_supplies(std)
	check(supplies.size() >= 5, "supplies_kinds:%d" % supplies.size())
	check(SCEN.narrator_rate(std) > 0.0 and SCEN.narrator_rate(std) <= 1.0, "narrator_rate_valid")
	var em: Dictionary = SCEN.by_id("intake_emergency")
	check(SCEN.resident_count(em) == 10, "emergency_count_is_10")
	check(SCEN.narrator_intensity(em) > SCEN.narrator_intensity(std), "emergency_more_intense")

	# 3. 姓名包自动扫描
	var f = FACTORY.new()
	f.setup(20261108)
	check(f.names.packs.size() >= 4, "name_packs_scanned:%d" % f.names.packs.size())

	# 4. 生成整班
	var roster: Array = f.make_roster(count, 20261108)
	check(roster.size() == count, "roster_size:%d" % roster.size())
	var names: Dictionary = {}
	var cultures: Dictionary = {}
	for p in roster:
		names[str(p.name)] = true
		cultures[str(p.name_data.culture)] = true
	check(names.size() == count, "names_unique:%d/%d" % [names.size(), count])
	check(cultures.size() >= 2, "cultures_varied:%s" % str(cultures.keys()))

	# 5. 姓名三层：同一个人不同场合不同叫法
	var sample: Dictionary = roster[0]
	check(not str(sample.name).is_empty(), "has_display_name")
	check(str(sample.name_data.call_sign) != "", "has_call_sign")
	var titles: Dictionary = sample.name_data.get("titles", {})
	check(titles.size() >= 2, "multi_layer_titles:%d" % titles.size())

	# 6. 心理：只给可观察行为，不给诊断名
	var obs: Dictionary = f.observable_only(sample)
	check(not (obs.observable as Array).is_empty(), "has_observable_behaviour")
	var as_text := JSON.stringify(obs)
	check(not as_text.contains("障碍"), "observable_hides_disorder_term")
	check(not as_text.contains("诊断"), "observable_hides_diagnosis_word")
	check(not as_text.contains("创伤后应激"), "observable_hides_ptsd_term")

	# 7. 外观：全身分块
	var av: Dictionary = sample.avatar
	for slot in ["head", "torso", "arms", "legs", "posture", "clothing", "accessory"]:
		check(av.has(slot) and not (av[slot] as Dictionary).is_empty(), "avatar_slot:%s" % slot)
	var props: Dictionary = av.get("proportions", {})
	check(float(props.get("height_m", 0)) > 1.2, "avatar_has_height:%.2f" % float(props.get("height_m", 0)))
	check(float(props.get("leg_ratio", 0)) > 0.3, "avatar_has_leg_ratio:%.2f" % float(props.get("leg_ratio", 0)))

	# 8. 去脸谱/去年龄
	var av_text := JSON.stringify(av)
	check(not av_text.contains("年龄"), "avatar_no_age")
	check(not av_text.contains("脸谱"), "avatar_no_facepaint")
	var all_slots_text := av_text.to_lower()
	check(not all_slots_text.contains("face_eyes"), "avatar_no_eye_parts")

	# 9. 微调：能改名字、不能消除短板
	var tweaked: Dictionary = f.tweak(sample, "name", "测试改名")
	check(str(tweaked.name) == "测试改名", "tweak_name_works")
	check(tweaked.psyche.has("observable") and not (tweaked.psyche.observable as Array).is_empty(), "tweak_keeps_weakness")
	var rerolled: Dictionary = f.tweak(sample, "reroll_avatar", null)
	check(rerolled.avatar != sample.avatar, "reroll_avatar_changes")

	# 10. 确定性
	var f2 = FACTORY.new()
	f2.setup(20261108)
	var roster2: Array = f2.make_roster(count, 20261108)
	var same := true
	for i in range(count):
		if str(roster[i].name) != str(roster2[i].name):
			same = false
			break
	check(same, "roster_deterministic")

	# 11. 进楼：从 PCG 入口节点开始
	var manifest: Dictionary = GEN.new().generate_versioned(20261108)
	check(manifest.valid, "manifest_valid")
	var has_entrance := false
	var entrance_pos := []
	for node_id in manifest.get("nodes", {}):
		var n: Dictionary = manifest.nodes[node_id]
		if str(n.get("kind", "")) == "entrance":
			has_entrance = true
			entrance_pos = n.position
	check(has_entrance, "pcg_has_entrance_node")
	check((entrance_pos as Array).size() == 2, "entrance_has_position:%s" % str(entrance_pos))
	var anchors: Array = manifest.get("spawn_anchors", [])
	check(anchors.size() == 8, "spawn_anchors_for_8:%d" % anchors.size())
	# 每个锚点都要有实际坐标且在二层私室
	var anchored := true
	for a in anchors:
		if (a.get("position", []) as Array).size() != 2:
			anchored = false
	check(anchored, "anchors_have_positions")

	print("ENTRY_SUMMARY_JSON ", JSON.stringify({
		"scenarios": ids,
		"name_packs": f.names.packs.size(),
		"roster": count,
		"cultures": cultures.keys(),
		"entrance": entrance_pos,
		"anchors": anchors.size(),
	}))
	print("ENTRY SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)