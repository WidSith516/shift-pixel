extends SceneTree
## 共病系统探针：最多两种、主次权重、加权合并、交互。
const CB = preload("res://comorbidity.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
	else:
		failures.append(label)
		printerr("CB FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	CB.setup()
	var ids: Array = CB.all_ids()
	check(ids.size() == 24, "conditions_24:%d" % ids.size())

	# 1. 生成组合：最多两种
	var max_n := 0
	var with_secondary := 0
	for s in range(30):
		var combo: Array = CB.make_comorbid(1000 + s, ids)
		max_n = maxi(max_n, combo.size())
		if combo.size() == 2:
			with_secondary += 1
	check(max_n <= 2, "max_two:%d" % max_n)
	check(with_secondary > 0, "some_have_secondary:%d" % with_secondary)

	# 2. 主次权重
	var test_combo := [
		{"id": "hypervigilance", "weight": 1.0, "role": "primary"},
		{"id": "social_withdrawal", "weight": 0.6, "role": "secondary"},
	]
	var issues: Array = CB.validate_combo(test_combo)
	check(issues.is_empty(), "valid_combo:%s" % str(issues))

	# 3. 非法组合
	check(not CB.validate_combo([]).is_empty(), "empty_invalid")
	check(not CB.validate_combo([{"id":"a","weight":1.0},{"id":"b","weight":0.6},{"id":"c","weight":0.6}]).is_empty(), "three_invalid")
	check(not CB.validate_combo([{"id":"hypervigilance","weight":1.5,"role":"primary"}]).is_empty(), "bad_weight_invalid")
	check(not CB.validate_combo([{"id":"nonexistent","weight":1.0,"role":"primary"}]).is_empty(), "unknown_invalid")

	# 4. 合并行为：主障碍全保留，次障碍部分
	var obs: Array = CB.merged_observable(test_combo)
	check(obs.size() > 5, "merged_observable:%d" % obs.size())
	var from_primary := 0
	var from_secondary := 0
	for o in obs:
		if str(o.source) == "hypervigilance":
			from_primary += 1
		elif str(o.source) == "social_withdrawal":
			from_secondary += 1
	check(from_primary > from_secondary, "primary_dominates:%d>%d" % [from_primary, from_secondary])

	# 5. 合并防御权重
	var defs: Dictionary = CB.merged_defense_weights(test_combo)
	check(defs.size() > 2, "merged_defenses:%d" % defs.size())
	var total := 0.0
	for k in defs:
		total += float(defs[k])
	check(absf(total - 1.0) < 0.05, "weights_normalized:%.2f" % total)
	check(defs.has("scanning") and defs.has("avoidance"), "has_both_sources")

	# 6. 单障碍
	var single := [{"id": "hypervigilance", "weight": 1.0, "role": "primary"}]
	var d1: Dictionary = CB.merged_defense_weights(single)
	var total1 := 0.0
	for k in d1:
		total1 += float(d1[k])
	check(absf(total1 - 1.0) < 0.05, "single_normalized:%.2f" % total1)

	# 7. 交互
	var dyn: Dictionary = CB.dynamics("hypervigilance", "social_withdrawal")
	check(str(dyn.kind) == "reinforcing", "reinforcing:%s" % str(dyn.kind))
	check(str(dyn.note) != "", "dynamics_note")
	var dyn2: Dictionary = CB.dynamics("attachment_anxiety", "attachment_avoidance")
	check(str(dyn2.kind) == "conflicting", "conflicting:%s" % str(dyn2.kind))
	var dyn3: Dictionary = CB.dynamics("chronic_pain", "grief_unresolved")
	check(str(dyn3.kind) == "neutral", "neutral:%s" % str(dyn3.kind))

	# 8. 描述
	var desc: Dictionary = CB.describe(test_combo)
	check(str((desc.primary as Dictionary).id) == "hypervigilance", "desc_primary")
	check(str((desc.secondary as Dictionary).id) == "social_withdrawal", "desc_secondary")
	check(str(desc.note) != "", "desc_note")

	# 9. 完整画像
	var prof: Dictionary = CB.build_profile(test_combo)
	check(bool(prof.get("valid", false)), "profile_valid")
	check((prof.observable as Array).size() > 5, "profile_observable")
	check((prof.defense_weights as Dictionary).size() > 2, "profile_defenses")
	check((prof.needs as Array).size() > 0, "profile_needs")
	check(not (prof.dynamics as Dictionary).is_empty(), "profile_dynamics")

	# 10. 诊断词不出现
	var text := JSON.stringify(prof)
	var banned := ["抑郁", "焦虑症", "精神障碍", "诊断", "症状"]
	var found := 0
	for w in banned:
		if text.contains(w):
			found += 1
	check(found == 0, "no_diagnosis:%d" % found)

	print("CB_SUMMARY_JSON ", JSON.stringify({
		"conditions": ids.size(),
		"max_combo": max_n,
		"with_secondary": with_secondary,
		"dynamics_kinds": ["reinforcing", "conflicting", "neutral"],
	}))
	print("CB SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("CB FAILS | ", JSON.stringify(failures.slice(0, 6)))
	quit(0 if failures.is_empty() else 1)