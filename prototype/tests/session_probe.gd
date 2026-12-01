extends SceneTree
## session_probe — 会话组装：前文五字段 / 五族选项 / 多防御叠加 / 手段与防御的作用
##   ① 防御叠加：只保留 >0.01，按权重降序
##   ② 五族选项齐全，且每族至少 3 条措辞；选项**不含后果预演**
##   ③ 前文包含全部字段（目标/张力/病因/防御/关系/自身状态/此前目标/记忆）
##   ④ 提示词渲染含各字段，且不含"后果/成功率"这类预演词
##   ⑤ 手段作用：激进会加固防御，戳穿会削弱，顺着他最小

const SA = preload("res://session_assembly.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("SS PASS | ", label)
	else:
		failures.append(label)
		printerr("SS FAIL | ", label)

func _actor() -> Dictionary:
	return {"id": "r1", "name": "李长治", "goal": "把班表换掉",
		"tension": "被点名时说不出话", "diagnosis": "回避型人格", "severity": 0.62,
		"defenses": {"denial": 0.7, "rationalization": 0.45, "projection": 0.0}}

func _initialize() -> void:
	# ① 防御叠加
	var st: Array = SA.defense_stack(_actor())
	check(st.size() == 2, "defense_stack_drops_zero:%d" % st.size())
	check(str((st[0] as Dictionary)["id"]) == "denial", "defense_sorted_by_weight")
	check(absf(float((st[0] as Dictionary)["weight"]) - 0.7) < 0.001, "defense_weight_kept")
	check(str((st[0] as Dictionary)["label"]) == "否认", "defense_label_cn")

	# ② 选项
	var opts: Array = SA.options_for([])
	check(opts.size() == 5, "five_families:%d" % opts.size())
	var fams := {}
	for o in opts:
		var od: Dictionary = o
		fams[str(od["family"])] = true
		check((od["verbs"] as Array).size() >= 3, "verbs_per_family:%s" % str(od["family"]))
	for need in ["gentle", "forceful", "deceive", "defense", "probe"]:
		check(fams.has(need), "family_%s" % need)
	var only_gentle: Array = SA.options_for(["gentle"])
	check(only_gentle.size() == 1, "family_filter_works")

	# ③ 前文
	var ctx: Dictionary = SA.build_context(_actor(), 0.35,
		["上一段被要求重做班表", "在走廊被当众点名"], {"fatigue": 62, "trust": 38,
		"sick": true, "anger": 55, "last_goal": "把责任推给夜班"})
	check(str(ctx["goal"]) != "", "ctx_goal")
	check(str(ctx["tension"]) != "", "ctx_tension")
	check(str(ctx["diagnosis"]) != "", "ctx_diagnosis")
	check((ctx["defenses"] as Array).size() == 2, "ctx_defenses")
	check(absf(float(ctx["relation"]) - 0.35) < 0.001, "ctx_relation")
	check(bool((ctx["self_state"] as Dictionary)["sick"]), "ctx_self_sick")
	check(str(ctx["prior_goal"]) == "把责任推给夜班", "ctx_prior_goal")
	check((ctx["memories"] as Array).size() == 2, "ctx_memories")
	check(absf(float(ctx["severity"]) - 0.62) < 0.001, "ctx_severity")

	# ④ 提示词
	var p: String = SA.render_prompt(ctx, "两人为最后一份口粮争执")
	check(p.find("主要目的") >= 0, "prompt_has_goal")
	check(p.find("防御机制（叠加）") >= 0, "prompt_has_stacked_defense")
	check(p.find("否认") >= 0 and p.find("合理化") >= 0, "prompt_lists_defenses")
	check(p.find("与此前行为目标") >= 0 or p.find("此前行为目标") >= 0, "prompt_has_prior_goal")
	check(p.find("当前事件") >= 0, "prompt_has_event")
	check(p.find("后果") < 0 and p.find("成功率") < 0, "prompt_has_no_consequence_preview")

	# ⑤ 手段作用
	var a1: Dictionary = SA.apply_move("forceful", "施压", st)
	check(float(a1["net_delta"]) > 0.0, "forceful_hardens_defense:%.2f" % float(a1["net_delta"]))
	var a2: Dictionary = SA.apply_move("defense", "戳穿", st)
	check(float(a2["net_delta"]) < 0.0, "pierce_weakens:%.2f" % float(a2["net_delta"]))
	var a3: Dictionary = SA.apply_move("defense", "顺着他", st)
	var a4: Dictionary = SA.apply_move("gentle", "倾听", st)
	check(absf(float(a3["net_delta"])) < absf(float(a1["net_delta"])),
		"going_along_is_gentlest")
	check(absf(float(a4["net_delta"])) < absf(float(a2["net_delta"])),
		"listening_weaker_than_piercing")
	check((a1["per_defense"] as Array).size() == 2, "per_defense_reported")
	var a5: Dictionary = SA.apply_move("nonsense", "x", st)
	check(not bool(a5["family_known"]), "unknown_family_flagged")

	print("SS SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("SS FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)
