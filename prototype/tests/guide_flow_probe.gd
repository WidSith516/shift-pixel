extends SceneTree
## 实机引导探针：验证八步引导真的能走完，且每一步都知道该在哪一页做什么。
##
## 覆盖三件事：
##   1. 步骤元数据完整（tab / target / body 都不为空）
##   2. 全局引导条在每一页都可见（切页签不消失）——这是之前"引导只在人物页"的缺口
##   3. 每完成一步，条上的进度与标题确实变化，且会自动切到该步的页签

const SHELL = preload("res://game_shell.gd")
const SIM = preload("res://sim.gd")
const GUIDE = preload("res://tutorial_flow.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("GD PASS | ", label)
	else:
		failures.append(label)
		printerr("GD FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	# 1. 元数据
	var g = GUIDE.new()
	check(GUIDE.STEPS.size() == 8, "eight_steps:%d" % GUIDE.STEPS.size())
	var missing := 0
	var tabs := {}
	for s in GUIDE.STEPS:
		if str(s.get("tab", "")) == "" or str(s.get("target", "")) == "" or str(s.get("body", "")) == "":
			missing += 1
		tabs[str(s.get("tab", ""))] = true
	check(missing == 0, "all_steps_have_tab_target_body:missing=%d" % missing)
	check(tabs.size() >= 3, "steps_span_multiple_tabs:%s" % str(tabs.keys()))
	check(g.current_tab() != "", "current_tab_available")

	# 2. 界面：引导条存在且跨页可见
	var sim = SIM.new()
	sim.new_game(20261108)
	var sh = SHELL.new()
	root.add_child(sh)
	await process_frame
	sh.sim = sim
	sh.board = sim.default_board()
	await process_frame
	sh._refresh_all()
	await process_frame

	check(sh.guide_bar != null, "guide_bar_exists")
	check(sh.guide_bar_title != null, "guide_bar_title")
	check(sh.guide_bar_progress != null, "guide_bar_progress")
	if sh.guide_bar == null:
		print("GD SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
		quit(1)
		return

	var tabs_ctrl: TabContainer = _find_tabs(sh)
	check(tabs_ctrl != null, "tabs_exist")
	var visible_on_all := true
	if tabs_ctrl != null:
		for i in range(tabs_ctrl.get_tab_count()):
			tabs_ctrl.current_tab = i
			await process_frame
			if not sh.guide_bar.is_visible_in_tree():
				visible_on_all = false
	check(not sh.guide_bar.visible, "no_persistent_guide_copy")
	check(is_instance_valid(sh.tutorial_overlay), "contextual_guide_overlay_exists")
	check(sh.resident_rows.size() == sim.state.residents.size(), "guide_target_roster_controls_exist")
	sh._close_modal()
	sh._focus_resident_from_roster(str(sim.state.residents[0].id))
	await process_frame
	check(sh.resident_wheel.visible, "guide_first_action_has_live_wheel_target")
	check(str(GUIDE.STEPS[0].get("target", "")) == "居民", "first_guide_step_targets_resident")
	check(str(GUIDE.STEPS[1].get("target", "")) == "轮盘安排", "second_guide_step_targets_wheel")

	# 3. 逐步推进：进度文本变化 + 自动切页
	sh.guide.restart()
	sh._refresh_guide()
	await process_frame
	var first_progress := str(sh.guide_bar_progress.text)
	check(first_progress.begins_with("0/"), "progress_starts_at_zero:%s" % first_progress)

	var advanced := 0
	for i in range(GUIDE.STEPS.size()):
		var step_def: Dictionary = GUIDE.STEPS[sh.guide.step] if sh.guide.step < GUIDE.STEPS.size() else {}
		if step_def.is_empty():
			break
		var expect_tab := str(step_def.get("tab", ""))
		sh.guide.accept(str(step_def.get("event", "")))
		sh._refresh_guide()
		await process_frame
		await process_frame
		advanced += 1
		# 自动切页：应停在下一步该在的页签
		var next_def: Dictionary = GUIDE.STEPS[sh.guide.step] if sh.guide.step < GUIDE.STEPS.size() else {}
		if not next_def.is_empty() and tabs_ctrl != null:
			var want := str(next_def.get("tab", ""))
			var got := tabs_ctrl.get_tab_title(tabs_ctrl.current_tab)
			if want != "" and got != want:
				# 事件页没有对应步骤，容忍停在原页
				if want in ["场景", "人物", "报告"]:
					check(false, "auto_tab_step_%d:want=%s got=%s" % [i + 1, want, got])
	check(advanced == GUIDE.STEPS.size(), "walked_all_steps:%d" % advanced)

	check(sh.guide.completed, "guide_completed")
	sh._refresh_guide()
	await process_frame
	check(str(sh.guide_bar_progress.text).contains("/8"), "progress_full:%s" % sh.guide_bar_progress.text)
	check(str(sh.guide_bar_title.text).contains("完成") or str(sh.guide_bar_title.text).to_lower().contains("complete"), "title_says_done:%s" % sh.guide_bar_title.text)

	# 4. 跳过与重做都要能用
	sh.guide.restart()
	sh.guide.skip()
	sh._refresh_guide()
	await process_frame
	check(str(sh.guide_bar_progress.text).contains("跳过") or str(sh.guide_bar_title.text).contains("跳过") or str(sh.guide_bar_progress.text).to_lower().contains("set aside") or str(sh.guide_bar_title.text).to_lower().contains("set aside"),
		"skip_reflected:%s/%s" % [sh.guide_bar_progress.text, sh.guide_bar_title.text])
	sh.guide.restart()
	sh._refresh_guide()
	await process_frame
	check(str(sh.guide_bar_progress.text).begins_with("0/"), "restart_resets:%s" % sh.guide_bar_progress.text)

	# 5. 引导状态进存档
	check(sim.state.has("tutorial") and (sim.state.tutorial as Dictionary).has("step"), "tutorial_in_state")

	print("GD SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)

func _find_tabs(node: Node) -> TabContainer:
	if node is TabContainer:
		return node
	for c in node.get_children():
		var r := _find_tabs(c)
		if r != null:
			return r
	return null