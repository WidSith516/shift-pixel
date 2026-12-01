extends SceneTree
## 动态响应探针：候选生成、自由输入解析、响应应用、提示词、测试脚本。
const DR = preload("res://dynamic_response.gd")
const FACTORY = preload("res://resident_factory.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("DR PASS | ", label)
	else:
		failures.append(label)
		printerr("DR FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var f = FACTORY.new()
	f.setup(20261108)
	var roster: Array = f.make_roster(4, 20261108)
	var a: Dictionary = roster[0]
	var b: Dictionary = roster[1]
	# 给 a 一个防御
	var st := {"active": {"intellectualizing": {"intensity": 0.8, "remaining": 3, "started": 0,
		"target_type": "specific_person", "protects": []}}, "accumulators": {}, "history": []}
	a["defense_state"] = st

	var event := {
		"id": "ev1", "template": "misread", "label": "读错了意思",
		"text": "%s 说了一句，%s 听成了另一句。" % [str(a.name), str(b.name)],
		"severity": 0.6, "tension": 0.55, "a": str(a.id), "b": str(b.id),
		"dominant": "关系", "state": "pending", "age": 0,
	}

	# 1. 候选生成
	var cands: Array = DR.candidate_responses(event, a, b)
	check(cands.size() >= 4, "candidates:%d>=4" % cands.size())
	check(cands.size() <= 6, "candidates_capped:%d<=6" % cands.size())
	var kinds: Dictionary = {}
	for c in cands:
		kinds[str(c.kind)] = true
	check(kinds.has("direct") and kinds.has("defer"), "has_always_available")
	check(kinds.has("address_defense"), "has_address_defense")
	# 每个候选都有完整字段
	var incomplete := 0
	for c in cands:
		for key in ["id", "kind", "label", "desc", "effect"]:
			if not c.has(key):
				incomplete += 1
	check(incomplete == 0, "all_candidates_complete")

	# 2. 针对防御的候选用了正确措辞
	var addr: Dictionary = {}
	for c in cands:
		if str(c.kind) == "address_defense":
			addr = c
	check(str(addr.get("effective_defense", "")) == "intellectualizing", "address_targets_correct_defense")
	check(str(addr.get("label", "")) != "", "address_has_label:%s" % str(addr.get("label", "")))

	# 3. 自由输入解析
	var parses := [
		["把他们分开", "separate"],
		["我来调解一下", "mediate"],
		["先放着吧", "defer"],
		["直接解决", "direct"],
	]
	for pair in parses:
		var p: Dictionary = DR.parse_free_input(str(pair[0]), event, a, b)
		check(bool(p.get("ok", false)), "parse_ok:%s" % str(pair[0]))
		check(str(p.get("kind", "")) == str(pair[1]), "parse_kind:%s->%s" % [str(pair[0]), str(p.get("kind", ""))])

	# 未识别输入有低置信度兜底
	var unknown: Dictionary = DR.parse_free_input("随便说点什么", event, a, b)
	check(bool(unknown.get("ok", false)), "unknown_still_ok")
	check(float(unknown.get("confidence", 1.0)) < 0.5, "unknown_low_confidence:%.2f" % float(unknown.get("confidence", 1.0)))

	# 4. 自由输入 → 响应对象
	var fr: Dictionary = DR.free_input_to_response("把他们分开", event, a, b)
	check(bool(fr.get("ok", false)), "free_to_response_ok")
	check(str((fr.get("response", {}) as Dictionary).get("kind", "")) == "separate", "free_response_kind")

	# 5. 应用响应
	var relations := {str(a.id): {str(b.id): 30.0}, str(b.id): {str(a.id): 30.0}}
	var applied: Dictionary = DR.apply_response(event, cands[0], a, b, relations)
	check(str((applied.event as Dictionary).state) == "resolved", "response_resolves")
	check((applied.event as Dictionary).has("resolution"), "has_resolution")
	check(str(applied.get("note", "")) != "", "has_note")

	# 6. defer 不解决，只老化
	var defer_c: Dictionary = {}
	for c in cands:
		if str(c.kind) == "defer":
			defer_c = c
	var deferred: Dictionary = DR.apply_response(event, defer_c, a, b, relations)
	check(str((deferred.event as Dictionary).state) == "deferred", "defer_not_resolved")
	check(int((deferred.event as Dictionary).get("age", 0)) > 0, "defer_ages")

	# 7. 针对防御的响应会降低防御强度
	var before_int := float((st.active.intellectualizing as Dictionary).get("intensity", 1.0))
	var addr_applied: Dictionary = DR.apply_response(event, addr, a, b, relations)
	var after_int := float((a.defense_state.active.intellectualizing as Dictionary).get("intensity", 1.0))
	check(after_int < before_int, "address_defense_reduces:%.2f->%.2f" % [before_int, after_int])

	# 8. 组合提示词
	var prompt: String = DR.build_system_prompt(a, b, event, relations, 0)
	check(prompt.length() > 200, "prompt_length:%d" % prompt.length())
	check(prompt.contains(str(a.name)), "prompt_has_name")
	check(prompt.contains(str(b.name)), "prompt_has_partner")
	check(prompt.contains("规则"), "prompt_has_rules")
	check(prompt.contains("JSON"), "prompt_has_json_spec")
	# 提示词本身不能含诊断词
	var banned := ["抑郁", "焦虑", "障碍", "诊断", "症状", "创伤后应激"]
	var bad := 0
	for w in banned:
		if prompt.contains(w):
			bad += 1
	check(bad == 0, "prompt_no_diagnosis")

	# 9. 测试判定标准
	check(DR.DIALOGUE_TEST_CRITERIA.size() == 8, "test_criteria_8:%d" % DR.DIALOGUE_TEST_CRITERIA.size())
	var with_how := 0
	for c in DR.DIALOGUE_TEST_CRITERIA:
		if str(c.get("how", "")) != "":
			with_how += 1
	check(with_how == 8, "all_criteria_have_method")

	# 10. 10 轮测试脚本
	var script_10: Array = DR.build_test_script(a, b, event)
	check(script_10.size() == 10, "test_script_10_rounds:%d" % script_10.size())
	var rounds_ok := true
	for i in range(script_10.size()):
		if int(script_10[i].get("round", 0)) != i + 1:
			rounds_ok = false
	check(rounds_ok, "rounds_sequential")

	print("DR_SUMMARY_JSON ", JSON.stringify({
		"candidates": cands.size(),
		"kinds": kinds.keys(),
		"prompt_len": prompt.length(),
		"criteria": DR.DIALOGUE_TEST_CRITERIA.size(),
		"script_rounds": script_10.size(),
	}))
	print("DR SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)