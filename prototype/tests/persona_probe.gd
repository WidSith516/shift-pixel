extends SceneTree
## persona_adapter 探针：结构化输出、离线 mock、诊断词过滤、合法性校验、回退。
const PERSONA = preload("res://persona_adapter.gd")
const DIRECTOR = preload("res://role_director.gd")
const FACTORY = preload("res://resident_factory.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("PA PASS | ", label)
	else:
		failures.append(label)
		printerr("PA FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var f = FACTORY.new()
	f.setup(20261108)
	var roster: Array = f.make_roster(8, 20261108)
	var p: Dictionary = roster[0]

	# 1. 离线 mock 返回完整结构
	var pa = PERSONA.new()
	root.add_child(pa)
	await process_frame
	pa.set_backend("offline_mock")
	var r: Dictionary = pa.request_feedback(p, "ration", {"hour": 0.0, "approach": "offer"})
	check(bool(r.get("ok", false)), "mock_ok")
	for key in ["decision", "reason", "utterance", "thought", "confidence", "source"]:
		check(r.has(key), "mock_has_%s" % key)
	check(["accept", "bargain", "refuse"].has(str(r.decision)), "mock_decision_valid:%s" % str(r.decision))
	check(str(r.source) == "offline_mock", "mock_source")

	# 2. 诊断词过滤
	var dirty := {"decision": "accept", "reason": "抑郁", "utterance": "我有焦虑障碍", "thought": "创伤后应激"}
	var clean: Dictionary = PERSONA.validate_output(dirty)
	check(bool(clean.get("ok", false)), "sanitize_still_ok")
	var joined := str(clean.utterance) + str(clean.thought) + str(clean.reason)
	check(not PERSONA.contains_diagnosis(joined), "sanitize_removes_diagnosis:%s" % joined)

	# 3. 非法 decision 被拒
	var bad: Dictionary = PERSONA.validate_output({"decision": "maybe", "utterance": "x"})
	check(not bool(bad.get("ok", true)), "invalid_decision_rejected")

	# 4. 空 utterance 被拒
	var empty: Dictionary = PERSONA.validate_output({"decision": "accept", "utterance": ""})
	check(not bool(empty.get("ok", true)), "empty_utterance_rejected")

	# 5. 超长被截断
	var long_u := ""
	for i in range(100):
		long_u += "字"
	var trunc: Dictionary = PERSONA.validate_output({"decision": "accept", "utterance": long_u})
	check(str(trunc.utterance).length() <= 40, "utterance_truncated:%d" % str(trunc.utterance).length())

	# 6. 未启用时返回 false
	var pa2 = PERSONA.new()
	root.add_child(pa2)
	await process_frame
	var r2: Dictionary = pa2.request_feedback(p, "ration", {})
	check(not bool(r2.get("ok", true)), "disabled_returns_false")

	# 7. local 后端返回 false（让上层走本地规则）
	pa2.set_backend("local")
	var r3: Dictionary = pa2.request_feedback(p, "ration", {})
	check(not bool(r3.get("ok", true)), "local_backend_declines")

	# 8. 接进 role_director：mock 模式下走 persona
	var dir = DIRECTOR.new()
	dir.persona = pa
	dir.backend = "model"
	var fb: Dictionary = dir.feedback_for(p, "ration", "offer", 0.0)
	check(fb.has("decision") and fb.has("utterance"), "director_uses_persona")
	check(str(fb.source) == "offline_mock", "director_source:%s" % str(fb.source))

	# 9. persona 不可用时回退本地规则
	var dir2 = DIRECTOR.new()
	dir2.backend = "model"
	dir2.persona = null
	var fb2: Dictionary = dir2.feedback_for(p, "ration", "offer", 0.0)
	check(fb2.has("decision"), "fallback_local_works")
	check(str(fb2.source) == "local_rule", "fallback_source:%s" % str(fb2.source))

	# 10. 八个人都能拿到反馈
	var ok_count := 0
	for person in roster:
		var fr: Dictionary = pa.request_feedback(person, "archive", {"hour": 1.0, "approach": "offer"})
		if bool(fr.get("ok", false)):
			ok_count += 1
	check(ok_count == 8, "all_eight_respond:%d" % ok_count)

	# 11. 反馈随状态变化（疲劳高时更容易讨价/拒绝）
	var tired: Dictionary = p.duplicate(true)
	tired.fatigue = 95
	var tired_r: Dictionary = pa.request_feedback(tired, "maintenance", {"hour": 0.0, "approach": "offer"})
	check(bool(tired_r.get("ok", false)), "tired_responds")
	check(str(tired_r.decision) in ["bargain", "refuse"], "tired_bargains_or_refuses:%s" % str(tired_r.decision))

	# 12. status() 结构
	var st: Dictionary = pa.status()
	check(st.has("backend") and st.has("used") and st.has("limit"), "status_structure")

	print("PA_SUMMARY_JSON ", JSON.stringify({
		"backend": pa.backend,
		"sample": {"decision": r.decision, "utterance": r.utterance, "thought": r.thought},
		"all_respond": ok_count,
	}))
	print("PA SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)