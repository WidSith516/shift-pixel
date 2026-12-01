extends SceneTree
## persona_card_probe — 人物卡格式 + 回声门禁
##   ① 卡片是"要点 + 示例 + 禁例"，不是标签行
##   ② 卡里不出现权重与防御 id：那些对生成没用，只会变成可复述的噪声
##   ③ 示例句只给语域，最多三句，带引号
##   ④ 关系分四档说法
##   ⑤ 回声门禁：照抄示例、含元话术、含提示残片都拦下
##   ⑥ 干净的一句话放行

const SA = preload("res://session_assembly.gd")
const TW = preload("res://talk_window.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("PC PASS | ", label)
	else:
		failures.append(label)
		printerr("PC FAIL | ", label)


func _actor() -> Dictionary:
	return {"id": "resident_02", "name": "李长治", "goal": "把班表换掉",
		"tension": "被点名时说不出话", "diagnosis": "社交回避", "severity": 0.62,
		"defenses": {"denial": 0.72, "rationalization": 0.40}}


func _initialize() -> void:
	var card := SA.persona_card(_actor(),
		{"fatigue": 62, "anger": 55, "sick": true},
		["上一段被要求重做班表", "在走廊被当众点名"], 0.34,
		["记不清了。", "都行，你们定。", "……我能不说吗。"])
	print("CARD>>>\n", card, "\n<<<CARD")

	# ① 结构
	check(card.find("【人物】李长治") >= 0, "has_person")
	check(card.find("【最在意】把班表换掉") >= 0, "has_goal")
	check(card.find("【怕的是】被点名时说不出话") >= 0, "has_tension")
	check(card.find("【他惯用的说法】") >= 0, "has_defences_as_words")
	check(card.find("【怎么说话】") >= 0, "has_voice")
	check(card.find("【此刻】") >= 0, "has_state")
	check(card.find("【对管理者】") >= 0, "has_relation")
	check(card.find("【记得】") >= 0, "has_memories")
	check(card.find("【不能说】") >= 0, "has_ban_list")
	check(card.find("二十字以内") >= 0, "has_length_rule")

	# ② 不泄漏内部量
	check(card.find("0.72") < 0, "no_defence_weight")
	check(card.find("denial") < 0, "no_defence_id")
	check(card.find("diagnosis") < 0, "no_english_key")
	check(card.find("instruction") < 0, "no_instruction_key")
	check(card.find("社交回避") < 0, "no_diagnosis_name")

	# ③ 示例
	check(card.find("「记不清了。」") >= 0, "sample_quoted")
	check(card.find("「都行，你们定。」") >= 0, "sample_second")
	check(card.find("「……我能不说吗。」") >= 0, "sample_third")
	var many := SA.persona_card(_actor(), {}, [], 0.5,
		["一", "二", "三", "四", "五"])
	var quoted_n := 0
	for i in range(1, 6):
		if many.find("「%s」" % ["一二三四五".substr(i - 1, 1)]) >= 0:
			quoted_n += 1
	check(quoted_n == 3, "samples_capped_at_three:%d" % quoted_n)

	# ④ 四档
	check(SA.trust_phrase(0.8).find("信得过") >= 0, "trust_high")
	check(SA.trust_phrase(0.4).find("确定") >= 0, "trust_mid")
	check(SA.trust_phrase(0.1).find("防着") >= 0, "trust_low")
	check(SA.trust_phrase(-0.4).find("怕") >= 0, "trust_negative")
	for dx in ["社交回避", "过度警觉", "依恋焦虑", "情感麻木"]:
		var a := _actor()
		a["diagnosis"] = dx
		check(SA.voice_hint(a) != "", "voice_hint:%s" % dx)

	# ⑤⑥ 回声门禁
	var w = TW.new()
	get_root().add_child(w)
	await process_frame
	var samples := ["记不清了。", "都行，你们定。"]
	check(w._is_echo("记不清了。", samples), "echo_exact")
	check(w._is_echo("我记不清了。真的。", samples), "echo_embedded")
	check(w._is_echo("对不起，我刚才说错了。", samples), "echo_meta_apology")
	check(w._is_echo("不超过30字。", samples), "echo_instruction_leak")
	check(w._is_echo("diagnosis: 社交回避 0.62", samples), "echo_tag_leak")
	check(w._is_echo("【人物】李长治", samples), "echo_card_leak")
	check(not w._is_echo("门是我锁的吗？", samples), "clean_passes")
	check(not w._is_echo("", samples), "empty_not_echo")
	# 旁白不是台词：第三人称开头、带引号包台词，都要拦
	check(w._is_echo("他说：“嗯。”", samples), "echo_narration_prefix")
	check(w._is_echo("他强调自己没做错。", samples), "echo_narration_third_person")
	check(w._is_echo("对方没有回答。", samples), "echo_narration_other")
	check(w._is_echo("“我没事。”", samples), "echo_quoted_reply")
	check(not w._is_echo("我没事。", samples), "plain_first_person_passes")

	# ⑦ 目标由代码算：goal_current 优先，且改过要说出来
	var a2 := _actor()
	a2["goal_current"] = "先把水弄回来"
	var c2 := SA.persona_card(a2, {}, [], 0.3, [])
	check(c2.find("【最在意】先把水弄回来") >= 0, "goal_current_wins")
	check(c2.find("【他刚改了主意】") >= 0, "goal_change_announced")
	check(c2.find("以前想的是「把班表换掉」") >= 0, "old_goal_named")
	var a3 := _actor()
	a3["goal_current"] = "把班表换掉"
	var c3 := SA.persona_card(a3, {}, [], 0.3, [])
	check(c3.find("【他刚改了主意】") < 0, "no_change_no_noise")

	print("PC SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("PC FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)
