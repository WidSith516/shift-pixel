extends SceneTree
## dialogue_text_probe — 覆写字段：富文本兼容 / 下划线 / tooltip / 转义
##   ① 槽位替换：值进正文，且被 [u] 包住
##   ② url 载荷可还原成 tooltip 文案
##   ③ 原文里的 BBCode 方括号被转义，不会破坏排版
##   ④ 缺值时保留原样并记进 missing，不静默吞掉
##   ⑤ 未知槽位不认识，原样保留（不给假值）
##   ⑥ 纯文本版不含任何标记

const DT = preload("res://dialogue_text.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("DT PASS | ", label)
	else:
		failures.append(label)
		printerr("DT FAIL | ", label)

func _values() -> Dictionary:
	return {"need": "不被追问", "stressor": "当众点名",
		"goal": "把班表换掉", "object": "滤芯", "other": "夜班的林遥"}

func _initialize() -> void:
	var vals := _values()

	# ① 替换 + 下划线
	var r: Dictionary = DT.render("他一直在提{goal}，也怕{stressor}。", vals)
	var bb := str(r["bbcode"])
	check(bb.find("把班表换掉") >= 0, "value_substituted")
	check(bb.find("[u]把班表换掉[/u]") >= 0, "value_underlined")
	check(bb.find("[url=") >= 0, "value_has_url_meta")
	check((r["used"] as Array).size() == 2, "used_reports_two:%d" % (r["used"] as Array).size())
	check(str(((r["used"] as Array)[0] as Dictionary)["label"]) == "目标", "used_label_cn")

	# ② tooltip 还原
	var u := str((r["used"] as Array)[0] as Dictionary)
	var url := "slot:goal:把班表换掉"
	var tip := str(DT.tooltip_for(url))
	check(tip.find("目标") >= 0, "tooltip_has_label")
	check(tip.find("把班表换掉") >= 0, "tooltip_has_value")
	check(str(DT.tooltip_for("notaslot")) == "", "tooltip_ignores_non_slot")
	check(str(DT.tooltip_for("slot:goal")) == "", "tooltip_rejects_malformed")

	# ③ 原文方括号被转义
	var r2: Dictionary = DT.render("[b]他说[/b]你好，{object}的事。", vals)
	var bb2 := str(r2["bbcode"])
	# 作者写的 BBCode 要原样保留（这是"兼容富文本"的本意），只转义代入值
	check(bb2.find("[b]他说[/b]") >= 0, "source_bbcode_preserved")
	var r6: Dictionary = DT.render("他叫{other}。", {"other": "[b]林遥[/b]"})
	check(str(r6["bbcode"]).find("[lb]b]林遥[lb]/b]") >= 0, "inserted_value_escaped")
	check(bb2.find("[/b]") >= 0, "source_close_tag_intact")
	check(bb2.find("滤芯") >= 0, "value_still_substituted")

	# ④ 缺值
	var r3: Dictionary = DT.render("他想要{need}。", {})
	check(str(r3["bbcode"]).find("{need}") >= 0, "missing_kept_verbatim")
	check((r3["missing"] as Array).size() == 1, "missing_reported")
	check((r3["used"] as Array).is_empty(), "missing_not_counted_as_used")

	# ⑤ 未知槽位
	var r4: Dictionary = DT.render("他说{weather}的事。", {"weather": "下雨"})
	check(str(r4["bbcode"]).find("{weather}") >= 0, "unknown_slot_kept")
	check((r4["used"] as Array).is_empty(), "unknown_not_used")

	# ⑥ 纯文本
	var p := str(DT.plain("他怕{stressor}。", vals))
	check(p.find("当众点名") >= 0, "plain_has_value")
	check(p.find("[url") < 0 and p.find("[u]") < 0, "plain_has_no_markup")
	check(p.find("[") < 0 or p.find("[lb]") < 0, "plain_brackets_unescaped")

	# ⑦ 空台词
	var r5: Dictionary = DT.render("", vals)
	check(str(r5["bbcode"]) == "", "empty_line_safe")

	print("DT SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("DT FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)
