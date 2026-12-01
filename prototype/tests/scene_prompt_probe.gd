extends SceneTree
## scene_prompt_probe — 完整前文组装（人物 + 说话方式 + 处境 + 身边 + 最近）
##   ① 八个簇的说话方式互不相同：口语化程度、句长上限、口癖都不一样
##   ② 个人可以覆写口癖（同名覆写优先）
##   ③ 有 world 时，卡片包含处境与身边人；没有时不出现这两节
##   ④ 处境只写越线的那几条，且最多三条
##   ⑤ 身边人最多两个，且跳过自己
##   ⑥ 示例句来自口癖档案，不是台词池（避免模型照抄池子）
##   ⑦ 收尾句的长度上限来自这个人的档案
##   ⑧ 口癖命中可以数出来（用来统计"像不像他"）

const SS = preload("res://speech_style.gd")
const SP = preload("res://scene_prompt.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("SP PASS | ", label)
	else:
		failures.append(label)
		printerr("SP FAIL | ", label)


func _actor(dx: String, name: String = "某人") -> Dictionary:
	return {"id": "r1", "name": name, "diagnosis": dx, "goal": "把班表换掉",
		"goal_current": "先把水弄回来", "tension": "被点名时说不出话",
		"severity": 0.6, "defenses": {"denial": 0.7}}


func _world() -> Dictionary:
	return {"stock": {"water": 0, "food": 3}, "pollution": 70, "reliability": 22,
		"order": 80, "scrutiny": 20,
		"present": [{"name": "林遥", "relation": "还算说得来", "state": "一脸疲色"},
			{"name": "岑舟", "relation": "不太对付", "state": ""},
			{"name": "胡无咎", "relation": "没什么交情", "state": "在生气"}]}


func _initialize() -> void:
	# ① 八簇各不相同
	var dxs := ["社交回避", "过度警觉", "依恋焦虑", "情感麻木",
		"强迫性检查", "情绪失调", "侵入性回忆", "习得性无助"]
	var seen := {}
	var levels := {}
	for dx in dxs:
		var st := SS.resolve(_actor(dx))
		seen["%s|%d|%s" % [st["level"], int(st["max_len"]), ",".join(st["tics"])]] = true
		levels[str(st["cluster"])] = true
	check(levels.size() == 8, "eight_clusters:%d" % levels.size())
	check(seen.size() == 8, "eight_distinct_styles:%d" % seen.size())

	# ② 个人覆写
	var li := SS.resolve(_actor("社交回避", "李长治"))
	check((li["tics"] as Array).size() == 2, "resident_override_tics:%d" % (li["tics"] as Array).size())
	var cen := SS.resolve(_actor("过度警觉", "岑舟"))
	check(int(cen["max_len"]) == 10, "resident_override_len:%d" % int(cen["max_len"]))
	var other := SS.resolve(_actor("过度警觉", "无名氏"))
	check(int(other["max_len"]) == 12, "cluster_default_len:%d" % int(other["max_len"]))

	# ③ 有 world / 无 world
	var with_w := SP.build(_actor("社交回避", "李长治"),
		{"fatigue": 66, "anger": 20, "sick": false}, ["上一段被要求重做班表"], 0.34, _world())
	var without := SP.build(_actor("社交回避", "李长治"),
		{"fatigue": 66, "anger": 20, "sick": false}, ["上一段被要求重做班表"], 0.34, {})
	check(with_w.find("【处境】") >= 0, "env_section_present")
	check(with_w.find("【身边】") >= 0, "present_section_present")
	check(without.find("【处境】") < 0, "no_env_without_world")

	# ④ 只写越线的，且最多三条
	check(with_w.find("水快没了") >= 0, "env_water")
	check(with_w.find("水泵时好时坏") >= 0, "env_pump")
	check(with_w.find("味道压不住") >= 0, "env_pollution")
	check(with_w.find("配给箱空了") < 0, "env_skips_untripped_food")
	check(with_w.find("没人听安排") < 0, "env_skips_untripped_order")
	var many := _world()
	many["order"] = 10
	many["scrutiny"] = 80
	var capped := SP.build(_actor("社交回避", "李长治"), {}, [], 0.0, many)
	var semis := capped.split("【处境】")
	check(semis.size() == 2, "one_env_section")
	var env_part := str(semis[1]).split("\n")[0]
	check(env_part.count("；") <= 2, "env_capped_at_three")

	# ⑤ 身边最多两人，跳过自己
	check(with_w.find("林遥") >= 0, "present_first")
	check(with_w.find("岑舟") >= 0, "present_second")
	check(with_w.find("胡无咎") < 0, "present_capped_at_two")
	var selfw := _world()
	selfw["present"] = [{"name": "李长治", "relation": "", "state": ""}]
	var solo := SP.build(_actor("社交回避", "李长治"), {}, [], 0.0, selfw)
	check(solo.find("【身边】") < 0, "skips_self")

	# ⑥ 示例来自档案
	var brief := SP.build(_actor("社交回避", "李长治"), {}, [], 0.0, {})
	check(brief.find("「说不清。」") >= 0, "samples_from_speech_profile")
	check(brief.find("【他的语域，例】") >= 0, "samples_section")

	# ⑦ 长度上限跟着人走
	check(brief.find("12 字以内") >= 0, "len_rule_from_style")
	var short := SP.build(_actor("情感麻木", "胡无咎"), {}, [], 0.0, {})
	check(short.find("6 字以内") >= 0, "len_rule_short_for_numb")

	# ⑧ 口癖命中（用簇默认，没有个人覆写的那套）
	var st := SS.resolve(_actor("社交回避", "无名氏"))
	check((st["tics"] as Array).size() == 3, "cluster_tics_three")
	check(SS.tics_hit(st, "行吧，都行。") == 1, "tics_hit_one")
	check(SS.tics_hit(st, "都行，随便，说不清。") == 3, "tics_hit_three")
	check(SS.tics_hit(st, "我知道了。") == 0, "tics_hit_none")

	# 卡片整体不泄漏内部量
	check(with_w.find("0.34") < 0, "no_relation_float")
	check(with_w.find("denial") < 0, "no_defence_id")
	check(with_w.find("diagnosis") < 0, "no_english_key")

	print("CARD2>>>\n", with_w, "\n<<<CARD2")
	print("SP SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("SP FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)
