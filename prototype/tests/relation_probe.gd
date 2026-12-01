extends SceneTree
## relation_probe — 关系五维 + 记忆闭环
##   ① 维度从单一好感度拆成五维，初值 50=没有定论
##   ② 不同应对族/措辞按不同方向改维度（威胁升畏惧、戳穿升了解、安抚升亲近）
##   ③ 写回时 clamp 在 0–100
##   ④ 维度 → 一句「他怎么看你」，且不播报数值
##   ⑤ sim.apply_talk 真的落进 state.relations
##   ⑥ 记忆：上限 8 条、低显著性先掉、按显著性取前 N 进前文
##   ⑦ 对话窗发出 exchanged，外层据此落账（一次往来 = 改维度 + 留记忆）

const REL = preload("res://relation_model.gd")
const SIM = preload("res://sim.gd")
const TW = preload("res://talk_window.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("RP PASS | ", label)
	else:
		failures.append(label)
		printerr("RP FAIL | ", label)


func _init_dims() -> Dictionary:
	var d := REL.blank()
	check(d.size() == 5, "five_dims:%d" % d.size())
	check(int(d["trust"]) == 50, "initial_neutral_trust")
	return d


func _initialize() -> void:
	# ①
	var store: Dictionary = {}
	var d0: Dictionary = REL.get_dims(store, "r1", REL.YOU)
	check(d0.size() == 5, "five_dims:%d" % d0.size())
	check(int(d0["trust"]) == 50, "initial_neutral_trust")
	check(store.has("r1>you"), "key_is_directional")

	# ② 方向相反的两族
	var g: Dictionary = REL.deltas_for("gentle", "安抚")["deltas"]
	check(int(g["closeness"]) > 0, "gentle_raises_closeness")
	check(int(g["fear"]) < 0, "gentle_lowers_fear")
	var a: Dictionary = REL.deltas_for("forceful", "威胁")["deltas"]
	check(int(a["fear"]) > int(g["fear"]), "threat_raises_fear_more")
	check(int(a["trust"]) < 0, "threat_lowers_trust")
	var df: Dictionary = REL.deltas_for("defense", "戳穿")["deltas"]
	check(int(df["understanding"]) > 0, "confront_raises_understanding")
	check(int(df["trust"]) < 0, "confront_lowers_trust")
	# 威胁比施压更狠
	var a2: Dictionary = REL.deltas_for("forceful", "施压")["deltas"]
	check(int(a["fear"]) > int(a2["fear"]), "threat_harsher_than_pressure")

	# ③ clamp
	store = {}
	for i in range(20):
		REL.apply(store, "r1", REL.YOU, "forceful", "威胁")
	check(int(REL.get_dims(store, "r1", REL.YOU)["fear"]) <= 100, "clamped_high")
	store = {}
	for i in range(20):
		REL.apply(store, "r1", REL.YOU, "gentle", "安抚")
	check(int(REL.get_dims(store, "r1", REL.YOU)["fear"]) >= 0, "clamped_low")
	# weight 0 不改
	store = {"a>b": REL.blank()}
	var before := int(REL.get_dims(store, "a", "b")["trust"])
	REL.apply(store, "a", "b", "forceful", "威胁", 0.0)
	check(int(REL.get_dims(store, "a", "b")["trust"]) == before, "zero_weight_no_change")

	# ④ 评价文案
	var afraid := REL.blank()
	afraid["fear"] = 78
	afraid["trust"] = 22
	var e1: Dictionary = REL.evaluate(afraid)
	check(str(e1["label"]).find("躲着你") >= 0, "label_afraid")
	var close := REL.blank()
	close["trust"] = 74
	close["closeness"] = 68
	check(str(REL.evaluate(close)["label"]).find("自己人") >= 0, "label_close")
	var owes := REL.blank()
	owes["debt"] = 80
	check(str(REL.evaluate(owes)["label"]).find("欠你的") >= 0, "label_debt")
	# 文本里不出现数字
	var has_digit := false
	for ch in str(e1["label"]):
		if ch >= "0" and ch <= "9":
			has_digit = true
	check(not has_digit, "label_has_no_digits")
	check(REL.rows(close).size() == 5, "rows_five")

	# ⑤ sim 落账
	var sm = SIM.new()
	sm.new_game(20261120)
	var who := ""
	for p in sm.state.residents:
		if not bool(p.get("dead", false)):
			who = str(p.id)
			break
	check(who != "", "has_resident")
	var trust0 := int(sm.relation_dims(who)["trust"])
	var fear0 := int(sm.relation_dims(who)["fear"])
	sm.apply_talk(who, "forceful", "威胁")
	check(int(sm.relation_dims(who)["fear"]) > fear0, "sim_talk_raises_fear")
	check(int(sm.relation_dims(who)["trust"]) < trust0, "sim_talk_lowers_trust")
	var ev: Dictionary = sm.relation_of(who)
	check(ev.has("label") and str(ev["label"]) != "", "sim_relation_label")
	# 角色之间
	sm.apply_between(who, str(sm.state.residents[1].id), "gentle", "倾听")
	var bid := str(sm.state.residents[1].id)
	check(sm.relation_dims(who, bid)["trust"] > 50, "between_a_to_b_moved")
	check(sm.state.relations.has("%s>%s" % [who, bid]), "between_stored")

	# 提到在场的人：小幅上升，且不改信任方向
	var b_id := str(sm.state.residents[1].id)
	var trust_before := int(sm.relation_dims(who, b_id)["trust"])
	sm.apply_mention(who, b_id)
	var md := sm.relation_dims(who, b_id)
	check(int(md["closeness"]) > 50, "mention_raises_closeness")
	check(int(md["understanding"]) > 50, "mention_raises_understanding")
	check(int(md["trust"]) == trust_before, "mention_keeps_trust")
	check(sm.apply_mention(who, who).is_empty(), "mention_self_ignored")

	# ⑥ 记忆
	for i in range(10):
		sm.remember(who, "记忆%d" % i, "talk", 1)
	check(sm.memories_for(who, 20).size() <= 8, "memory_capped")
	sm.remember(who, "最重要的一件事", "talk", 5)
	var got: Array = sm.memories_for(who, 3)
	check(got.size() == 3, "memory_limit:%d" % got.size())
	check(str(got[0]) == "最重要的一件事", "high_salience_first:%s" % str(got[0]))
	# 低显著性被挤掉：塞满 1 级再塞一条 5 级，5 级必须还在
	check(sm.memories_for(who, 8).has("最重要的一件事"), "high_salience_survives")

	# ⑦ 对话窗发 exchanged
	var w = TW.new()
	var turns: Array = []
	w.setup({"id": who, "name": "李长治", "goal": "把班表换掉",
		"tension": "被点名时说不出话", "diagnosis": "回避型人格", "severity": 0.62,
		"defenses": {"denial": 0.72, "rationalization": 0.4}},
		{"fatigue": 62, "trust": 38, "anger": 55, "sick": true, "last_goal": "夜班"},
		0.35, sm.memories_for(who, 4), null)
	get_root().add_child(w)
	for i in range(3):
		await process_frame
	w.exchanged.connect(func(t: Dictionary): turns.append(t))
	w._select_family("defense")
	w._apply("defense", "戳穿")
	await process_frame
	check(turns.size() == 1, "exchanged_emitted:%d" % turns.size())
	if not turns.is_empty():
		check(str(turns[0].get("said", "")) != "", "turn_has_player_line")
		check(str(turns[0].get("reply", "")) != "", "turn_has_reply")
		check(str(turns[0].get("verb", "")) == "戳穿", "turn_has_verb")

	# 「他对你」由外层算、窗口只显示
	check(w._their_view != null, "their_view_label_exists")
	w.set_their_view("他对你：他躲着你")
	check(str(w._their_view.text).find("躲着你") >= 0, "their_view_settable")

	print("RP SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("RP FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)
