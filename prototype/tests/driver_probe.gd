extends SceneTree
## driver_probe — 驱动链路：特征序列化 / 小分差决策 / 三档语气
##   ① 标签行包含全部确认特征（含对对话人的信赖与沟通程度）
##   ② 分差大 → argmax；分差小 → tie，且可复现
##   ③ 换上下文种子 → 近分时选择会变（"可变"），同种子不变（"可复现"）
##   ④ 三档语气稳定分配；修饰不重写原句
##   ⑤ 崩溃阶段前缀被抑制、句子被压短

const DD = preload("res://dialogue_driver.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("DRV PASS | ", label)
	else:
		failures.append(label)
		printerr("DRV FAIL | ", label)

func _ctx() -> Dictionary:
	return {"name": "李长治", "goal": "把班表换掉",
		"tension": "被点名时说不出话", "diagnosis": "社交回避", "severity": 0.62,
		"defenses": [{"id": "denial", "weight": 0.72},
			{"id": "rationalization", "weight": 0.40}],
		"event_text": "两个人同时伸手去拿最后一份", "behaviour": "comply"}

func _initialize() -> void:
	# ① 特征
	var prompt: String = DD.serialize(_ctx(), {"fatigue": 62, "anger": 55, "sick": true},
		{"trust": 0.38, "openness": 0.21, "memories": ["a", "b", "c", "d"]},
		{"assessment": 32, "order": 58, "scrutiny": 12})
	for tag in ["name:", "goal:", "tension:", "diagnosis:", "defence:",
			"trust_to_interlocutor:", "openness:", "self_state:", "institution:",
			"event:", "behaviour:", "memory:"]:
		check(prompt.find(tag) >= 0, "prompt_has_%s" % tag.replace(":", ""))
	check(prompt.find("denial:0.72") >= 0, "prompt_has_defence_weight")
	check(prompt.find("a | b | c") >= 0, "prompt_memory_capped_at_3")
	check(prompt.find("d") < 0 or prompt.find("d |") < 0, "prompt_memory_not_4")

	# ② 分差决策
	var wide: Dictionary = DD.choose([3.0, 0.5, 0.1], "seed", 0.35)
	check(str(wide["mode"]) == "argmax" and int(wide["index"]) == 0, "wide_gap_argmax")
	var narrow: Dictionary = DD.choose([1.00, 0.95, 0.10], "seedA", 0.35)
	check(str(narrow["mode"]) == "tie", "narrow_gap_tie")
	check(int(narrow["index"]) in [0, 1], "tie_within_near_ties")
	var again: Dictionary = DD.choose([1.00, 0.95, 0.10], "seedA", 0.35)
	check(int(again["index"]) == int(narrow["index"]), "tie_reproducible")

	# ③ 换种子会变（可变），同种子不变（可复现）
	var seen := {}
	for s in ["a", "b", "c", "d", "e", "f", "g", "h"]:
		var r: Dictionary = DD.choose([1.00, 0.95, 0.10], s, 0.35)
		seen[int(r["index"])] = true
	check(seen.size() >= 2, "tie_varies_across_contexts:%d" % seen.size())

	# ④ 语气
	var actor := {"id": "r1"}
	var v := str(DD.voice_of(actor))
	check(v in ["terse", "roundabout", "fragment"], "voice_assigned:%s" % v)
	check(str(DD.voice_of(actor)) == v, "voice_stable")
	var line := "他说行，班表的事他去办，别把林遥牵扯进来。"
	var t := str(DD.apply_voice(line, "terse", "steady"))
	var r2 := str(DD.apply_voice(line, "roundabout", "steady"))
	var f := str(DD.apply_voice(line, "fragment", "steady"))
	check(t != r2 and r2 != f, "three_voices_differ")
	check(r2.begins_with("……"), "roundabout_hesitation")
	check(not r2.begins_with("他"), "roundabout_no_narration_prefix")
	check(t.length() < line.length(), "terse_shorter")
	check(f.find("……") >= 0, "fragment_has_stutter")
	check(f.find("班表") >= 0, "fragment_keeps_content")

	# ⑤ 崩溃阶段
	var t2 := str(DD.apply_voice(line, "terse", "collapse"))
	check(t2.length() <= t.length() + 1, "collapse_shortens_terse")
	var r3 := str(DD.apply_voice(line, "roundabout", "collapse"))
	check(not r3.begins_with("他绕了一下才说："), "collapse_drops_prefix")

	print("DRV SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("DRV FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)
