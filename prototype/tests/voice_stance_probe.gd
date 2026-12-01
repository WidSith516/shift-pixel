extends SceneTree
## 文本立场化探针：确认界面文本真的带署名、有立场、不假装全知。
## 检查的是「渲染后的实际字符串」，不是数据字段。
const SIM = preload("res://sim.gd")
const VOICE = preload("res://voice_system.gd")
const SHELL = preload("res://game_shell.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("TEXT PASS | ", label)
	else:
		failures.append(label)
		printerr("TEXT FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	# 1. 多源指令：同一段有三份来源
	var v = VOICE.new()
	v.setup()
	var src0: Array = v.sources_for_shift(0)
	check(src0.size() >= 3, "shift0_has_three_sources:%d" % src0.size())
	var speakers: Dictionary = {}
	for s in src0:
		speakers[str(s.get("speaker", ""))] = true
	check(speakers.has("institution"), "shift0_has_institution")
	check(speakers.has("resident"), "shift0_has_resident")
	check(speakers.has("observer"), "shift0_has_observer")
	# 三份文本互不相同
	var texts: Dictionary = {}
	for s in src0:
		texts[str(s.get("text", ""))] = true
	check(texts.size() == src0.size(), "three_sources_differ:%d" % texts.size())
	# 每份都有覆盖边界
	for s in src0:
		check(str(s.get("limit", "")) != "", "source_has_limit:%s" % str(s.get("speaker", "")))

	# 2. 阶段名按发言人分开
	var running_inst: String = v.phase_label("running", "institution")
	var running_lived: String = v.phase_label("running", "resident")
	check(running_inst != running_lived, "phase_differs_by_speaker:%s vs %s" % [running_inst, running_lived])

	# 3. 任务名两套
	var dual := 0
	for key in SIM.TASK_ORDER:
		var t: Dictionary = SIM.TASKS[key]
		var arch := str(t.get("label", ""))
		var lived := str(t.get("lived", ""))
		if arch != "" and lived != "" and arch != lived:
			dual += 1
	check(dual == SIM.TASK_ORDER.size(), "all_tasks_dual_labelled:%d/%d" % [dual, SIM.TASK_ORDER.size()])

	# 4. 报告全部带署名
	var sim = SIM.new()
	sim.new_game(20261108)
	if str(sim.state.phase) == "review":
		sim.acknowledge_review()
	sim.execute(sim.default_board())
	var reports: Array = sim.state.reports
	check(reports.size() > 0, "reports_exist:%d" % reports.size())
	var unattributed := 0
	for r in reports:
		if str(r.get("speaker_kind", "")) == "":
			unattributed += 1
	check(unattributed == 0, "no_unattributed_reports:%d" % unattributed)

	# 5. 跑完九段，检查终局有发言人
	var guard := 0
	while not sim.state.finished and guard < 20:
		if str(sim.state.phase) == "review":
			sim.acknowledge_review()
		sim.execute(sim.default_board())
		guard += 1
	check(sim.state.finished, "reaches_ending")
	var e: Dictionary = sim.state.ending
	check(e.has("spokespeople"), "ending_has_spokespeople")
	if e.has("spokespeople"):
		var sp: Dictionary = e.spokespeople
		check(sp.size() >= 3, "ending_three_versions:%d" % sp.size())
		for key in ["career", "community", "testimony"]:
			check(sp.has(key), "ending_version_for:%s" % key)
			if sp.has(key):
				check(str(sp[key].get("covers", "")) != "", "ending_version_has_limit:%s" % key)
				check(str(sp[key].get("label", "")) != "", "ending_version_has_label:%s" % key)

	# 6. 终局不再用全知口吻宣称「必然破灭的是...」
	var fixed := str(e.get("fixed", ""))
	check(fixed != "", "ending_has_fixed_line")
	check(not fixed.contains("这就是全部的真相"), "ending_does_not_claim_omniscience")

	# 7. 渲染终局界面，检查实际输出的字符串带署名与边界
	var shell = SHELL.new()
	shell.sim = sim
	shell.voice = v
	root.add_child(shell)
	await process_frame
	var rendered := ""
	if shell.has_method("_report_view") and reports.size() > 0:
		# 找一条带 pair 的报告
		for r in reports:
			if str(r.get("pair_id", "")) != "":
				rendered = shell._report_view(r)
				break
	check(rendered != "", "report_view_renders")
	if rendered != "":
		check(rendered.contains("署名"), "rendered_has_attribution")
		check(rendered.contains("同一件事的另一种说法"), "rendered_has_second_voice")
		check(rendered.contains("覆盖不到") or rendered.contains("依据"), "rendered_has_limits")
		# 两侧的词都要出现
		check(rendered.contains("供给缺口") or rendered.contains("登记"), "rendered_has_institution_words")
		check(rendered.contains("不够吃") or rendered.contains("配额"), "rendered_has_lived_words")

	print("TEXT_SUMMARY_JSON ", JSON.stringify({
		"shift0_sources": src0.size(),
		"speakers": speakers.keys(),
		"tasks_dual": dual,
		"reports": reports.size(),
		"spokespeople": e.get("spokespeople", {}).keys(),
	}))
	print("TEXT SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)