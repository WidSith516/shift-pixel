extends SceneTree
## 可见性探针：技能等级、权重分解、匹配分必须在界面文本里真的出现。
const SHELL = preload("res://game_shell.gd")
const SIM = preload("res://sim.gd")
const FACTORY = preload("res://resident_factory.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("VIS PASS | ", label)
	else:
		failures.append(label)
		printerr("VIS FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	# 1. 造一个带技能与目标的名单，灌进 sim
	var f = FACTORY.new()
	f.setup(20261108)
	var roster: Array = f.make_roster(8, 20261108)
	var sim = SIM.new()
	sim.new_game(20261108)
	var shell = SHELL.new()
	root.add_child(shell)
	await process_frame
	# 关键：shell._ready() 会调用 sim.new_game 重置，必须在它之后注入名单
	shell.sim = sim
	sim.state.residents = roster
	sim.state.relationships = {}
	for p in roster:
		sim.state.relationships[str(p.id)] = {}
		for q in roster:
			if str(p.id) != str(q.id):
				sim.state.relationships[str(p.id)][str(q.id)] = 40
		sim.state.profile_notes[str(p.id)] = [str(p.get("boundary", ""))]
		sim.state.locations[str(p.id)] = 0
	# 名单替换后必须重建 ecology，否则 actors 里还是旧六人
	shell.ecology.setup(sim)

	# 2. 排班预览文本
	var text: String = shell._schedule_preview_text()
	check(text.length() > 400, "preview_has_content:%d" % text.length())

	# 3. 八个人都出现
	var names_found := 0
	for p in roster:
		if text.contains(str(p.name)):
			names_found += 1
	check(names_found == 8, "all_eight_in_preview:%d" % names_found)

	# 4. 权重公式可见
	check(text.contains("0.42"), "weight_skill_visible")
	check(text.contains("0.20"), "weight_goal_visible")
	check(text.contains("0.18"), "weight_fatigue_visible")
	check(text.contains("0.12"), "weight_will_visible")
	check(text.contains("0.08"), "weight_repeat_visible")

	# 5. 技能等级名可见
	var level_names := 0
	for lv in ["生手", "上手", "熟手", "老手", "行家"]:
		if text.contains(lv):
			level_names += 1
	check(level_names >= 1, "level_name_visible:%d" % level_names)

	# 6. 熟练度数字可见
	check(text.contains("熟练"), "proficiency_label_visible")
	check(text.contains("匹配分") or text.contains("→"), "match_score_visible")

	# 7. 技能进度条可见
	check(text.contains("[") and text.contains("#"), "progress_bar_visible")

	# 8. 角色详情面板应含技能与目标
	shell._select_person(str(roster[0].id), false)
	await process_frame
	var person_text: String = str(shell.person_copy.text)
	check(person_text.contains("手上有哪几样活"), "person_panel_has_skills")
	check(person_text.contains("他自己想要的"), "person_panel_has_goals")
	# 成长路径：未满级显示「距…还差」，满级显示「满级」
	check(person_text.contains("距「") or person_text.contains("满级"), "person_panel_has_growth:%s" % ("距" if person_text.contains("距「") else "满级"))
	check(person_text.contains("熟") or person_text.contains("生手") or person_text.contains("上手") or person_text.contains("老手") or person_text.contains("行家"), "person_panel_has_level")

	# 9. 角色详情不应含诊断词
	var OBS = preload("res://observation_layer.gd")
	check(not OBS.contains_diagnosis(person_text), "person_panel_no_diagnosis")

	# 10. 不应含文化族标签
	check(not person_text.contains("华北") and not person_text.contains("闽粤"), "no_culture_label")

	print("VIS SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)