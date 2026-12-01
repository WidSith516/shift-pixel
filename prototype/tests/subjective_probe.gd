extends SceneTree
## subjective_probe — 主观视角层：先不可靠，随了解加深改观
##   ① 低了解度：只给模糊印象，**绝不泄漏数值**
##   ② 中了解度：能说有一种防御在起作用，仍无数字
##   ③ 高了解度：给诊断与各层防御强度
##   ④ 同一角色在不同了解度下判断必须不同（改观可观测）
##   ⑤ 判定确定性：同输入同输出
##   ⑥ learn() 有上限、不倒退；shift_note 只在跨阈值时出现

const SV = preload("res://subjective_view.gd")
const SA = preload("res://session_assembly.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("SV PASS | ", label)
	else:
		failures.append(label)
		printerr("SV FAIL | ", label)

func _actor() -> Dictionary:
	return {"id": "r1", "name": "李长治", "diagnosis": "回避型人格",
		"defenses": {"denial": 0.72, "rationalization": 0.4}}

func _has_digits(s: String) -> bool:
	for ch in s:
		if ch >= "0" and ch <= "9":
			return true
	return false

func _initialize() -> void:
	var sv = SV.new()
	var act := _actor()
	var stack: Array = SA.defense_stack(act)

	# ① 低了解度
	var low: Dictionary = sv.observe(act, 0.1, stack)
	check(int(low["tier"]) == 0, "low_tier:0")
	check((low["reveals"] as Dictionary).is_empty(), "low_no_reveal")
	check(not _has_digits(str(low["label"])), "low_label_has_no_digits")
	check(float(low["confidence"]) < 0.35, "low_confidence_below_35")
	check(str(low["label"]).find("回避型") < 0, "low_hides_diagnosis")

	# ② 中了解度
	var mid: Dictionary = sv.observe(act, 0.5, stack)
	check(int(mid["tier"]) == 1, "mid_tier:1")
	check(not _has_digits(str(mid["label"])), "mid_label_has_no_digits")
	check(str(mid["label"]).find("回避型") < 0, "mid_hides_diagnosis")
	var mr: Dictionary = mid["reveals"]
	check(mr.has("defense_hint") and not mr.has("defenses"),
		"mid_reveals_hint_only")
	check(str(mr.get("defense_hint", "")) == "denial", "mid_hint_is_top_defense")

	# ③ 高了解度
	var hi: Dictionary = sv.observe(act, 0.9, stack)
	check(int(hi["tier"]) == 2, "high_tier:2")
	var hr: Dictionary = hi["reveals"]
	check(str(hr.get("diagnosis", "")) == "回避型人格", "high_reveals_diagnosis")
	check((hr.get("defenses", []) as Array).size() == 2, "high_reveals_all_defenses")
	check(str(hi["label"]).find("回避型") >= 0, "high_label_has_diagnosis")

	# ④ 改观可观测
	check(str(low["label"]) != str(hi["label"]), "judgement_changes_with_understanding")
	check(str(mid["label"]) != str(low["label"]), "mid_differs_from_low")

	# ⑤ 确定性
	var again: Dictionary = sv.observe(act, 0.1, stack)
	check(str(again["label"]) == str(low["label"]), "deterministic_same_input")

	# ⑥ learn / shift_note
	check(absf(sv.learn(0.2, 0.18) - 0.38) < 0.001, "learn_adds")
	check(absf(sv.learn(0.94, 0.5) - 0.95) < 0.001, "learn_caps_at_95")
	check(absf(sv.learn(0.5, -0.3) - 0.5) < 0.001, "learn_never_negative")
	check(str(sv.shift_note(0.2, 0.4, "李长治")).find("具体") >= 0, "note_vague_to_named")
	check(str(sv.shift_note(0.5, 0.8, "李长治")).find("看得懂") >= 0, "note_named_to_clear")
	check(str(sv.shift_note(0.2, 0.3, "李长治")) == "", "note_empty_without_crossing")
	check(str(sv.shift_note(0.9, 0.5, "李长治")).find("说不准") >= 0, "note_regress")

	print("SV SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("SV FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)
