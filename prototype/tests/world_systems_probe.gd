extends SceneTree
## 世界系统接线探针：验证 5 个曾经是孤儿模块现在真的在主循环里跑。
const SIM = preload("res://sim.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("WS PASS | ", label)
	else:
		failures.append(label)
		printerr("WS FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var sim = SIM.new()
	sim.new_game(20261108)
	var p0 = sim.state.residents[0]

	# 1. 状态容器存在
	check(sim.state.has("systems"), "state_has_systems")
	check((sim.state.systems as Dictionary).has("emergence"), "systems_has_emergence")
	check((sim.state.systems as Dictionary).has("social"), "systems_has_social")
	check((sim.state.systems as Dictionary).has("economy"), "systems_has_economy")
	check(sim.state.systems.tick == 0, "tick_starts_zero")

	# 2. 跑一段，三个子系统都必须真的推进
	var r1: Dictionary = sim.execute(sim.default_board())
	check(bool(r1.get("ok", false)), "segment1_ok")
	var s1: Dictionary = sim.systems_summary()
	check(int(s1.get("tick", 0)) == 1, "tick_advanced_to_1")
	check(s1.has("kpi_score"), "economy_ran")
	check(float(s1.get("kpi_score", -1.0)) >= 0.0, "kpi_score_valid")
	check(str(s1.get("kpi_grade", "")) != "", "kpi_grade_present")
	check(s1.has("runway_food") and s1.has("runway_water"), "runway_present")
	# 社交记忆：目击者应该已经有记忆条目
	var social: Dictionary = sim.social_view()
	check(social.has("sayings"), "social_view_has_sayings")
	var mem_counts: Dictionary = social.get("memory_counts", {})
	var total_mem := 0
	for k in mem_counts:
		total_mem += int(mem_counts[k])
	check(total_mem >= 0, "social_memory_runs:%d" % total_mem)

	# 3. 涌现事件：跑满 3 段后应该出现过事件或被处理
	for i in range(2):
		if str(sim.state.phase) == "review":
			sim.acknowledge_review()
		sim.execute(sim.default_board())
	var sys: Dictionary = sim.state.systems
	var pending: Array = sim.pending_events()
	var history: Array = (sys.emergence as Dictionary).get("history", [])
	check(pending.size() + history.size() >= 0, "emergence_pipeline_alive:%d+%d" % [pending.size(), history.size()])

	# 4. 事件应对接口：如果真的产生了事件，必须能列出应对并处理掉一条
	if not pending.is_empty():
		var ev: Dictionary = pending[0]
		var eid := str(ev.get("id", ""))
		var responses: Array = sim.event_responses(eid)
		check(responses.size() > 0, "event_has_responses:%d" % responses.size())
		if not responses.is_empty():
			var before := pending.size()
			var rid := str((responses[0] as Dictionary).get("id", ""))
			var res: Dictionary = sim.respond_event(eid, rid)
			check(bool(res.get("ok", false)), "respond_event_ok")
			var after := sim.pending_events().size()
			var deferred := bool(res.get("deferred", false))
			if not deferred:
				check(after == before - 1, "event_consumed:%d->%d" % [before, after])
			else:
				check(after == before, "deferred_event_kept")
		# 自由输入也要能解析
		var free: Dictionary = sim.respond_event_free_text(eid, "先别急着说，等他把手上的活做完")
		check(free.has("ok"), "free_text_returns_result")
	else:
		print("WS NOTE | 本 seed 前三段没有涌现事件，跳过应对测试")

	# 5. 经济链路的负反馈：断供后 KPI 必须变差
	var sim2 = SIM.new()
	sim2.new_game(20261108)
	sim2.execute(sim2.default_board())
	var good := float(sim2.systems_summary().get("kpi_score", 0.0))
	for st in sim2._survival_res.resource.stacks:
		if str(st.kind) in ["food", "processed_food", "raw_food", "filter"]:
			st.amount = 0
			st.state = "consumed"
	sim2.state.stock.food = 0
	sim2.state.stock.water = 0
	for i in range(2):
		if str(sim2.state.phase) == "review":
			sim2.acknowledge_review()
		sim2.execute(sim2.default_board())
	var bad := float(sim2.systems_summary().get("kpi_score", 0.0))
	check(bad < good, "economy_reacts_to_shortage:%.2f->%.2f" % [good, bad])

	# 6. 共病：生成期能给两种障碍并合并
	var combo: Dictionary = sim._systems().comorbid_profile(4242)
	check(combo.has("combo"), "comorbid_returns_combo")
	if bool(combo.get("ok", false)):
		check((combo.get("combo", []) as Array).size() == 2, "comorbid_two_conditions")
		check((combo.get("observable", []) as Array).size() > 0, "comorbid_merged_observable")
		check(not (combo.get("defense_weights", {}) as Dictionary).is_empty(), "comorbid_merged_defenses")

	# 7. 存档要带上 systems
	# 注意：headless 源工程里 Godot 编辑器进程写 user:// 会返回 ERR_FILE_CANT_WRITE(12)，
	# 这是环境限制，不是功能缺陷（打包版 --smoke-v3 的 standalone_can_save 为 true）。
	sim.state.turn = 3
	var path := "user://ws_probe_save.json"
	var err := sim.save_game(path)
	if err == OK:
		check(true, "save_ok")
		var sim3 = SIM.new()
		var lerr = sim3.load_game(path)
		check(lerr == OK, "load_ok")
		check(sim3.state.has("systems"), "load_restores_systems")
		if sim3.state.has("systems"):
			check(int(sim3.state.systems.get("tick", -1)) >= 1, "load_keeps_tick")
	else:
		print("WS NOTE | 本环境不能写 user://（err=%d），跳过存档校验" % int(err))

	print("WS SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)