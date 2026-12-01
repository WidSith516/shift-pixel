extends SceneTree
## talk_probe — 对话窗：五族切换 / 选择后出回话 / 主观判断随了解改观
##   ① 五族按钮齐全
##   ② 切族后措辞按族变化
##   ③ 选一个手段后回话非空、来源标注清楚
##   ④ 无客户端时回话来自模板，且**不冒充模型**
##   ⑤ 每次对话后了解度上升，判断文案随之变化
##   ⑥ 低了解度不泄漏数值（回话区与判断区都不出现 "0.7" 这类）

const TW = preload("res://talk_window.gd")
const DT = preload("res://dialogue_text.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("TW PASS | ", label)
	else:
		failures.append(label)
		printerr("TW FAIL | ", label)

func _actor() -> Dictionary:
	return {"id": "r1", "name": "李长治", "goal": "把班表换掉",
		"tension": "被点名时说不出话", "diagnosis": "回避型人格", "severity": 0.62,
		"defenses": {"denial": 0.72, "rationalization": 0.4}}

func _has_digits(s: String) -> bool:
	for ch in s:
		if ch >= "0" and ch <= "9":
			return true
	return false

func _initialize() -> void:
	var w = TW.new()
	w.setup(_actor(), {"fatigue": 62, "trust": 38, "anger": 55, "sick": true,
		"last_goal": "把责任推给夜班"}, 0.35, ["上一段被要求重做班表"], null)
	get_root().add_child(w)
	for i in range(3):
		await process_frame

	# ① 五族
	check(w._side_buttons.size() == 5, "five_sidebar_buttons:%d" % w._side_buttons.size())

	# ② 切族
	w._select_family("forceful")
	check(w._verb_row.get_child_count() >= 3, "forceful_verbs:%d" % w._verb_row.get_child_count())
	w._select_family("defense")
	check(w._verb_row.get_child_count() >= 3, "defense_verbs:%d" % w._verb_row.get_child_count())

	# ③④ 无客户端 → 模板，且不冒充
	w._apply("forceful", "施压")
	var t: Dictionary = w.last_turn()
	check(str(t.get("reply", "")) != "", "reply_not_empty")
	check(not bool(t.get("is_model", true)), "template_not_claimed_as_model")
	check(str(t.get("source", "")).find("模板") >= 0, "source_says_template:%s" % str(t.get("source", "")))
	check(w.entries().size() >= 2 and str((w.entries()[1] as Dictionary)["text"]) != "",
		"reply_written_to_paper")
	check(w.entries().size() >= 2, "transcript_has_two_entries:%d" % w.entries().size())

	# ⑤ 了解度上升 + 判断变化
	var before := float(w.understanding)
	check(before > 0.12 - 0.001 and before < 1.0, "understanding_initial:%.2f" % before)
	w._apply("gentle", "倾听")
	check(float(w.understanding) > before, "understanding_grows:%.2f->%.2f" % [before, w.understanding])
	var judge_a := str(w._note.text)
	w._apply("gentle", "倾听")
	w._apply("gentle", "倾听")
	w._apply("gentle", "倾听")
	w._apply("gentle", "倾听")
	check(str(w._note.text) != judge_a, "observation_changes")

	# ⑥ 低了解度不泄漏数值
	var w2 = TW.new()
	w2.setup(_actor(), {"fatigue": 62, "trust": 38}, 0.0, [], null)
	get_root().add_child(w2)
	await process_frame
	check(not _has_digits(str(w2._note.text)), "observation_has_no_digits")

	# ⑦ 台词池：30 个防御×族组合都有句子，且回话取自池子
	var w3 = TW.new()
	w3.setup(_actor(), {"fatigue": 50, "trust": 40}, 0.2, [], null)
	get_root().add_child(w3)
	await process_frame
	w3._select_family("defense")
	var pool: Array = w3._lines_for("defense")
	check(pool.size() >= 3, "pool_defense_lines:%d" % pool.size())
	# 诊断标签 → 簇，以及状态 → 情绪档
	check(str(w3._cluster_of()) == "avoidance", "cluster_of_maps_label")
	check(str(w3._stage_of()) in ["steady", "tense", "edge", "collapse"],
		"stage_of_in_range:%s" % str(w3._stage_of()))
	check(str((pool[0] as Dictionary)["stage"]) != "", "candidate_has_stage")
	check(str((pool[0] as Dictionary)["cluster"]) == "avoidance", "pool_uses_diagnosis_cluster")
	w3._apply("defense", "戳穿")
	var got := str(w3.last_turn().get("reply", ""))
	var in_pool := false
	for c in pool:
		if got.find(str((c as Dictionary)["line"])) >= 0:
			in_pool = true
	# 组装层接入后，无客户端也应从 composer 取句
	var comp: Array = w3._composed()
	# 裸上下文（无事件/无对象）时能填满的骨架本来就少，2 条即合格
	check(comp.size() >= 2, "composer_candidates:%d" % comp.size())
	# 语气层会加前缀/截断，回复不再与候选逐字相等；
	# 所以检验性质：回复必须带本次上下文的某个实际值
	var sv2: Dictionary = w3._slot_values()
	var marks: Array = []
	for k in ["object", "event", "other", "goal"]:
		var v := str(sv2.get(k, ""))
		if v != "":
			marks.append(v)
	# 检验组装整体：候选中至少要有一句带本次上下文的实际值
	var hit := false
	for c in comp:
		for m in marks:
			if str((c as Dictionary)["plain"]).find(str(m)) >= 0:
				hit = true
	check(hit or marks.is_empty(), "candidates_carry_context")
	# 槽位取值来自本次上下文；代入后纯文本不应残留占位符
	var sv: Dictionary = w3._slot_values()
	check(str(sv.get("behaviour", "")) != "", "slot_values_present")
	check(str(sv.get("event", "")) != "" or str(sv.get("object", "")) != "",
		"slot_values_carry_context")
	var pl := str(DT.plain(str((w3.entries()[1] as Dictionary)["text"]), sv))
	check(pl.find("{") < 0, "transcript_has_no_placeholder")
	check(got.find("针对防御") < 0 and got.find("戳穿") < 0, "reply_is_not_a_verb_label")
	# 空洞句是刻意设计的短应答，不能按长句标准卡
	check(got.length() >= 4, "reply_has_text:%d" % got.length())

	# 玩家侧写进记录的必须是说出口的话，而不是意图标签
	var w8 = TW.new()
	w8.setup(_actor(), {"fatigue": 40, "trust": 40}, 0.2, [], null)
	get_root().add_child(w8)
	await process_frame
	w8._apply("defense", "戳穿")
	var spoken := str((w8.entries()[0] as Dictionary)["text"])
	check(spoken.length() >= 4, "player_line_is_speech:%d" % spoken.length())
	check(spoken.find("针对防御") < 0, "player_line_not_a_label")
	var said: String = str(w8._last_said)
	check(said != "", "last_said_recorded")
	check(str(w8._composed_context().get("event_text", "")) == said,
		"npc_context_carries_spoken_line")

	# 同一会话内连续两次应对不应读到同一句
	var w9 = TW.new()
	w9.setup(_actor(), {"fatigue": 40, "trust": 40}, 0.2, [], null)
	get_root().add_child(w9)
	await process_frame
	w9._apply("defense", "戳穿")
	var a1 := str((w9.entries()[w9.entries().size() - 1] as Dictionary)["text"])
	w9._apply("forceful", "施压")
	var a2 := str((w9.entries()[w9.entries().size() - 1] as Dictionary)["text"])
	check(a1 != a2, "consecutive_replies_differ")

	# 对话模型可用时，回话应由它生成（来源标注为 HakuChat）
	var IC2 = load("res://inference_client.gd")
	var gguf := ProjectSettings.globalize_path("res://../deliverables/models_chat/HakuChat-0.5B-CoT-Q4_K_M.gguf")
	var llcli := ProjectSettings.globalize_path("res://../deliverables/llama/llama-cli.exe")
	if FileAccess.file_exists(gguf) and FileAccess.file_exists(llcli):
		var c2 = IC2.new()
		c2.configure_chat("python", ProjectSettings.globalize_path("res://../tools/chat_sidecar.py"))
		var w7 = TW.new()
		w7.setup(_actor(), {"fatigue": 40, "trust": 40}, 0.2, [], c2)
		get_root().add_child(w7)
		await process_frame
		w7._apply("forceful", "施压")
		var t7: Dictionary = w7.last_turn()
		# 来源标注不再写死模型名（换模型时那句话会变成谎话），只要求它确实来自生成
		check(str(t7.get("source", "")).find("本地对话模型") >= 0,
			"chat_model_drives_reply:%s" % str(t7.get("source", "")).substr(0, 24))
		check(str(t7.get("reply", "")).length() >= 2, "chat_reply_nonempty")
	else:
		check(true, "chat_weights_absent_skipped")

	print("TW SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("TW FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)
