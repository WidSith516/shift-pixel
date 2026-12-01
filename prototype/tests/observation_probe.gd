extends SceneTree
## 隐藏层探针：初期只看出勤与完成；异常累积到阈值才描述；诊断词永不出现。
const OBS = preload("res://observation_layer.gd")
const FACTORY = preload("res://resident_factory.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("OBS PASS | ", label)
	else:
		failures.append(label)
		printerr("OBS FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var f = FACTORY.new()
	f.setup(20261108)
	var roster: Array = f.make_roster(4, 20261108)
	var p: Dictionary = roster[0]

	# 1. 初始：只有出勤，没有观察
	var v1: Dictionary = OBS.visible_signals(p)
	check(v1.layer == 1, "initial_layer_1")
	check((v1.observations as Array).is_empty(), "no_observations_initially")
	check((v1.details as Array).is_empty(), "no_details_initially")
	check(v1.attendance.has("showed_up") and v1.attendance.has("completed"), "attendance_visible")

	# 2. 一次异常：仍然不显示
	OBS.note_incident(p, "late", "换班时间过了才到")
	var v2: Dictionary = OBS.visible_signals(p)
	check(v2.layer == 1, "one_incident_still_hidden")
	check((v2.observations as Array).is_empty(), "one_incident_no_observation")

	# 3. 两次：还是不显示（阈值是 3）
	OBS.note_incident(p, "late", "换班时间过了才到")
	var v3: Dictionary = OBS.visible_signals(p)
	check(v3.layer == 1, "two_incidents_still_hidden")

	# 4. 三次：出现可观察描述
	OBS.note_incident(p, "late", "换班时间过了才到")
	var v4: Dictionary = OBS.visible_signals(p)
	check(v4.layer == 2, "three_incidents_layer_2")
	check((v4.observations as Array).size() == 1, "observation_appears")
	check(str(v4.observations[0]) == "换班时间过了才到", "observation_is_behaviour")

	# 5. 描述里不能有诊断词
	for o in v4.observations:
		check(not OBS.contains_diagnosis(str(o)), "observation_clean:%s" % str(o))

	# 6. 八次：升级为细节层
	for i in range(5):
		OBS.note_incident(p, "late", "换班时间过了才到")
	var v5: Dictionary = OBS.visible_signals(p)
	check(v5.layer == 3, "eight_incidents_layer_3")
	check((v5.details as Array).size() == 1, "detail_appears")

	# 7. sanitize 真的过滤诊断词
	var dirty := "他有抑郁障碍和创伤后应激"
	var clean: String = OBS.sanitize(dirty)
	check(not OBS.contains_diagnosis(clean), "sanitize_removes_all:%s" % clean)
	check(clean != dirty, "sanitize_changed_text")

	# 8. 捏人页面的所有可观察文本都不含诊断词
	var all_clean := true
	for person in roster:
		var obs: Dictionary = f.observable_only(person)
		var text := JSON.stringify(obs)
		if OBS.contains_diagnosis(text):
			all_clean = false
	check(all_clean, "creator_text_free_of_diagnosis")

	# 9. 深层内部数据仍然保留（只是不显示）
	check(p.psyche.has("condition_id"), "internal_condition_retained")

	print("OBS SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)