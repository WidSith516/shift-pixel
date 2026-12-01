extends SceneTree
## 闭环验证：在真实 sim.execute 流程里，生存结算是否真的发生、死亡是否被记录、终局是否如实报告。
const SIM = preload("res://sim.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("LOOP PASS | ", label)
	else:
		failures.append(label)
		printerr("LOOP FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func _run_segment(sim, board_override: Dictionary = {}) -> Dictionary:
	if str(sim.state.phase) == "review":
		sim.acknowledge_review()
	var board: Dictionary = sim.default_board()
	for k in board_override:
		board[k] = board_override[k]
	return sim.execute(board)

func run() -> void:
	# 1. 正常供给下不应死人
	var sim = SIM.new()
	sim.new_game(20261108)
	check(sim.state.has("survival"), "survival_state_initialized")
	for i in range(3):
		_run_segment(sim)
	check(int(sim.state.survival.get("deaths", -1)) == 0, "no_death_under_normal_supply")
	check(sim.state.survival.has("visible"), "survival_reports_visible_stock")
	check(sim.state.survival.has("actual"), "survival_reports_actual_stock")

	# 2. 断供：把资源层的可消耗品清零后继续跑
	var surv = sim._survival_res
	check(surv != null, "resource_layer_attached_to_sim")
	if surv != null:
		# 控制夹具：关闭旧人数公式产出，移除清水、食物和滤材；否则“断供”仍可再生资源。
		sim.config["ration_work_output"] = 0
		sim.config["water_work_output"] = 0
		if sim.econ != null:
			sim.econ.items.clear()
		for st in surv.resource.stacks:
			if str(st.kind) in ["food", "processed_food", "raw_food", "water", "filter"]:
				st.amount = 0
				st.state = "consumed"
		var deaths_seen := 0
		for i in range(30):
			if str(sim.state.phase) == "review":
				sim.acknowledge_review()
			if sim.state.finished:
				break
			_run_segment(sim)
			deaths_seen = int(sim.state.survival.get("deaths", 0))
			if deaths_seen > 0:
				break
		check(deaths_seen > 0, "death_occurs_when_supply_cut:%d" % deaths_seen)
		check((sim.state.deaths as Array).size() > 0, "death_records_stored_on_state")
		if not (sim.state.deaths as Array).is_empty():
			var rec: Dictionary = sim.state.deaths[0]
			check(rec.has("cause_chain") and not (rec.cause_chain as Array).is_empty(), "recorded_death_has_chain")
			check(str(rec.get("decisive_stage", "")) != "", "recorded_death_has_stage")
			check(str(rec.get("who_decided", "")) != "", "recorded_death_has_accountability")
			check(int(rec.get("turn", -1)) >= 0, "recorded_death_has_turn")
		# 死亡必须出现在报告中
		var found_report := false
		for r in sim.state.reports:
			if str(r.get("kind", "")) == "survival":
				found_report = true
				break
		check(found_report, "death_appears_in_reports")

	# 3. 跑到终局，检查 ending.survival
	var guard := 0
	while not sim.state.finished and guard < 60:
		if str(sim.state.phase) == "review":
			sim.acknowledge_review()
		_run_segment(sim)
		guard += 1
	check(sim.state.finished, "reaches_ending")
	if sim.state.finished:
		check(sim.state.ending.has("survival"), "ending_has_survival")
		var s: Dictionary = sim.state.ending.get("survival", {})
		check(s.has("any_death") and bool(s.any_death), "ending_reports_actual_death")
		check(int(s.get("count", 0)) == (sim.state.deaths as Array).size(), "ending_death_count_matches")
		check(not str(sim.state.ending.get("fixed", "")).contains("不预设居民全灭"), "ending_text_updated")

	print("LOOP SUMMARY | passes=%d failures=%d deaths=%d" % [passes, failures.size(), (sim.state.deaths as Array).size()])
	quit(0 if failures.is_empty() else 1)