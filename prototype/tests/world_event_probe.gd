extends SceneTree
## world_event_probe — 世界事件：阈值闸门 / 每段上限 1 条 / 模型只写一句话
##   ① 平静状态不开闸（0 条是合法结果，不是故障）
##   ② 阈值命中才开闸，且按权重选出"最该发生的一件"
##   ③ 拥挤只数真正分了区的人：默认区 0 不算挤
##   ④ 涉事人由模块状态确定（优先对应岗位，其次最疲劳），不由模型编
##   ⑤ 模板句可读、含涉事人；每类事实都有句子
##   ⑥ 模型输出必须过校验（数字/字母/第一人称/过长都退回模板）
##   ⑦ 接进 sim.execute：真的长出一条事件，字段齐全、可被现有事件系统处理
##   ⑧ 每段上限 1 条；未处理堆满 4 条时不再新增

const WEG = preload("res://world_event_gen.gd")
const SIM = preload("res://sim.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("WE PASS | ", label)
	else:
		failures.append(label)
		printerr("WE FAIL | ", label)


## 假客户端：用来验证"模型输出不合格时退回模板"
class FakeClient:
	var text := ""
	var ok := true
	func status() -> String:
		return "local-chat"
	func generate(_prompt: String, _user: String, _max_tokens: int = 48, _temp: float = 0.4) -> Dictionary:
		return {"ok": ok, "text": text, "ms": 1, "reason": "" if ok else "fake-fail"}


class FakeScorer:
	var winner := 0
	func status() -> String:
		return "local-onnx"
	func score_candidates(cands: Array, _prompt: String, _ctx: Dictionary, _qtype: int = 0) -> Dictionary:
		var logs: Array = []
		for i in range(cands.size()):
			logs.append(0.1 if i == winner else -0.1)
		return {"ok": true, "logits": logs, "text": ""}


func _calm_state() -> Dictionary:
	return {"stock": {"water": 20, "food": 20, "parts": 5}, "reliability": 80,
		"pollution": 10, "order": 70, "scrutiny": 10, "residents": [], "relationships": {}}


func _initialize() -> void:
	# ① 平静不开闸
	var calm: Dictionary = _calm_state()
	var g: Dictionary = WEG.gate(calm)
	check(not bool(g["open"]), "calm_gate_closed")
	check((g["facts"] as Array).is_empty(), "calm_no_facts")

	# ② 阈值
	var s1: Dictionary = _calm_state()
	s1["stock"]["water"] = 0
	var g1: Dictionary = WEG.gate(s1)
	check(bool(g1["open"]), "water_gate_open")
	check(str(g1["top"]) == "water", "water_is_top")
	var s2: Dictionary = _calm_state()
	s2["stock"]["water"] = 0
	s2["reliability"] = 20
	var g2: Dictionary = WEG.gate(s2)
	check((g2["facts"] as Array).size() == 2, "two_facts:%d" % (g2["facts"] as Array).size())
	check(str(g2["top"]) == "water", "weight_picks_water_over_reliability")
	check(float(g2["severity"]) > 0.0, "severity_positive")
	var s3: Dictionary = _calm_state()
	s3["scrutiny"] = 80
	check(str(WEG.gate(s3)["top"]) == "scrutiny", "scrutiny_only_top")

	# ③ 拥挤
	var s4: Dictionary = _calm_state()
	s4["residents"] = [
		{"id": "a", "last_zone": 0}, {"id": "b", "last_zone": 0}, {"id": "c", "last_zone": 0}]
	check(WEG.crowd_of(s4) == 0, "default_zone_not_crowd")
	s4["residents"] = [
		{"id": "a", "last_zone": 2}, {"id": "b", "last_zone": 2},
		{"id": "c", "last_zone": 2}, {"id": "d", "last_zone": 1}]
	check(WEG.crowd_of(s4) == 3, "crowd_counts_real_zones:%d" % WEG.crowd_of(s4))

	# ④ 选人
	var s5: Dictionary = _calm_state()
	s5["residents"] = [
		{"id": "a", "name": "甲", "fatigue": 20, "last_zone": 2},
		{"id": "b", "name": "乙", "fatigue": 70, "last_zone": 1},
		{"id": "c", "name": "丙", "fatigue": 30, "last_zone": 3}]
	s5["last_board"] = {"assignments": {"a": {"task": "water"}}}
	var who: Dictionary = WEG.pick_people(s5, "water")
	check(str(who.get("a", "")) == "a", "task_match_preferred")
	check(str(who.get("b", "")) != "", "second_person_present")
	check(str(who.get("b", "")) != str(who.get("a", "")), "people_distinct")
	var who2: Dictionary = WEG.pick_people(s5, "pollution")
	check(str(who2.get("a", "")) == "b", "falls_back_to_fatigued")
	var single: Dictionary = {"residents": [{"id": "a", "name": "甲"}]}
	check(WEG.pick_people(single, "water").is_empty(), "needs_two_people")

	# ⑤ 模板
	for f in ["water", "food", "reliability", "pollution", "crowd", "order", "scrutiny", "conflict"]:
		var line := WEG.template_line(f, "李长治", "林遥", "净水间")
		check(line.length() > 6, "template_len:%s" % f)
		check(line.find("李长治") >= 0 or line.find("林遥") >= 0, "template_names:%s" % f)

	# ⑥ 校验
	check(not bool(WEG.validate("3 个人在门口")["ok"]), "reject_digits")
	check(not bool(WEG.validate("没有 abc")["ok"]), "reject_letters")
	check(not bool(WEG.validate("我看见他走了")["ok"]), "reject_first_person")
	check(not bool(WEG.validate("短")["ok"]), "reject_too_short")
	check(not bool(WEG.validate("他把水接进桶里".repeat(10))["ok"]), "reject_too_long")
	var good: Dictionary = WEG.validate("「他把最后一点水接进桶里，没接满。」")
	check(bool(good["ok"]), "accept_clean_sentence")
	check(str(good["text"]).find("「") < 0, "quotes_stripped")
	# 0.5B 的两种真实坏输出：复读、跑题
	check(not bool(WEG.validate("三峡三峡英文释文三峡三峡英文释文三峡三峡英文释文")["ok"]), "reject_repetition")
	check(not bool(WEG.validate("地理信息系统是个很大的领域值得研究", "李长治", "净水间")["ok"]),
		"reject_offtopic_when_context_given")
	check(bool(WEG.validate("李长治把最后一点水接进桶里")["ok"]),
		"accept_when_names_person")
	check(not bool(WEG.validate("他站了很久什么也没做", "李长治", "净水间")["ok"]),
		"reject_when_names_neither")

	# 客户端三态
	var no_client: Dictionary = WEG.compose("water", "李长治", "林遥", "净水间", null)
	check(not bool(no_client["is_model"]), "no_client_is_template")
	check(str(no_client["source"]).find("模板") >= 0, "no_client_source_says_template")
	var bad := FakeClient.new()
	bad.text = "3 号泵又停了"
	var rbad: Dictionary = WEG.compose("reliability", "李长治", "林遥", "维护间", bad)
	check(not bool(rbad["is_model"]), "bad_model_falls_back")
	check(str(rbad["source"]).find("模板兜底") >= 0, "fallback_source_explains")
	var okc := FakeClient.new()
	okc.text = "李长治把最后一点水接进桶里，没接满。"
	var rok: Dictionary = WEG.compose("water", "李长治", "林遥", "净水间", okc)
	check(bool(rok["is_model"]), "good_model_accepted")
	check(str(rok["text"]).find("水") >= 0, "model_text_used")
	# 跑题输出必须被门禁拦下，退回模板
	var off := FakeClient.new()
	off.text = "地理信息系统是个很大的领域"
	var roff: Dictionary = WEG.compose("water", "李长治", "林遥", "净水间", off)
	check(not bool(roff["is_model"]), "offtopic_rejected")
	check(str(roff["source"]).find("模板兜底") >= 0, "offtopic_source_explains")

	# ③ 打分器择句：模型不会写，但会在几种写法里挑
	var sc := FakeScorer.new()
	sc.winner = 1
	var rsc: Dictionary = WEG.compose("water", "李长治", "林遥", "净水间", sc)
	var vars_: Array = WEG.template_variants("water", "李长治", "林遥", "净水间")
	check(bool(rsc["is_model"]), "scorer_path_is_model")
	check(str(rsc["text"]) == str(vars_[1]), "scorer_picks_winner")
	check(str(rsc["source"]).find("打分器") >= 0, "scorer_source_named")

	# ⑦⑧ 接进 sim
	var sm = SIM.new()
	sm.new_game(20261121)
	sm.state.stock["water"] = 0
	sm.state.stock["food"] = 0
	var board: Dictionary = sm.default_board()
	var before := sm.pending_events().size()
	sm.execute(board)
	var after := sm.pending_events()
	var world_ev: Dictionary = {}
	for e in after:
		if str((e as Dictionary).get("template", "")).begins_with("world_"):
			world_ev = e
	check(not world_ev.is_empty(), "sim_created_world_event")
	if not world_ev.is_empty():
		check(str(world_ev.get("text", "")) != "", "event_has_text")
		check(str(world_ev.get("a", "")) != "", "event_has_person_a")
		check(str(world_ev.get("b", "")) != "", "event_has_person_b")
		check(float(world_ev.get("severity", 0.0)) > 0.0, "event_has_severity")
		check(str(world_ev.get("source", "")).find("世界事件") >= 0, "event_has_source")
		check(str(world_ev.get("limit", "")) != "", "event_declares_limit")
		# 可被现有事件系统接住（有应对，不是死事件）
		var resp: Array = sm.event_responses(str(world_ev.get("id", "")))
		check(resp.size() >= 1, "event_has_responses:%d" % resp.size())
	check(int(sm.state.get("world_event_turn", -1)) >= 0, "turn_recorded")
	check((sm.state.get("world_events", []) as Array).size() >= 1, "history_recorded")
	# 每段上限 1 条
	var n1 := 0
	for e in sm.pending_events():
		if str((e as Dictionary).get("template", "")).begins_with("world_"):
			n1 += 1
	check(n1 <= 1, "at_most_one_per_segment:%d" % n1)

	# 堆满时不再新增
	var sm2 = SIM.new()
	sm2.new_game(20261122)
	sm2.state.stock["water"] = 0
	sm2.state["systems"] = sm2._systems().init_state()
	var em: Dictionary = (sm2.state.systems as Dictionary).get("emergence", {})
	em["events"] = [
		{"id": "x1", "a": "a", "b": "b", "state": "pending"},
		{"id": "x2", "a": "a", "b": "b", "state": "pending"},
		{"id": "x3", "a": "a", "b": "b", "state": "pending"},
		{"id": "x4", "a": "a", "b": "b", "state": "pending"}]
	(sm2.state.systems as Dictionary)["emergence"] = em
	var r: Dictionary = sm2._world_event_step(99)
	check(r.is_empty(), "skips_when_pending_full")

	print("WE SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("WE FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)
