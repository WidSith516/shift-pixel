extends SceneTree
## 心理—资源—封闭设施闭环探针：隔离必须进入心理事件、资源配送与复核流程。
const SIM = preload("res://sim.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("CONFINEMENT PASS | ", label)
	else:
		failures.append(label)
		printerr("CONFINEMENT FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var sim = SIM.new()
	sim.new_game(20261108)
	var target := str(sim.state.residents[0].id)
	var board: Dictionary = sim.default_board()
	board.isolate = target
	board.reason = "需要保护性分开并在下一段复核"
	var result: Dictionary = sim.execute(board)
	check(bool(result.get("ok", false)), "isolated_segment_executes")
	check(sim.state.isolation.has(target), "isolation_is_active_for_one_segment")
	var person: Dictionary = sim.resident(target)
	check(str(person.get("last_action", "")) == "隔离期间留下申诉", "isolated_person_keeps_appeal")
	check((person.get("last_segment_tags", []) as Array).has("被限制接触"), "confinement_reaches_psychological_event_tags")
	check((person.get("last_segment_tags", []) as Array).has("无法离开"), "confinement_records_loss_of_exit")
	var saw_delivery_constraint := false
	for report in sim.state.reports:
		if str(report.get("kind", "")) == "self" and str(report.get("text", "")).find("隔离期间需要配送") >= 0:
			saw_delivery_constraint = true
			break
	check(saw_delivery_constraint, "isolation_changes_actual_delivery_condition")
	check(not sim.state.reports.is_empty(), "confinement_leaves_traceable_reports")

	if str(sim.state.phase) == "review":
		sim.acknowledge_review()
	var next_board: Dictionary = sim.default_board()
	var next_result: Dictionary = sim.execute(next_board)
	check(bool(next_result.get("ok", false)), "next_segment_after_review_executes")
	check(not sim.state.isolation.has(target), "isolation_expires_and_is_reviewed")
	var saw_review := false
	for report2 in sim.state.reports:
		if str(report2.get("kind", "")) == "restriction" and str(report2.get("source", "")).find("复核登记") >= 0:
			saw_review = true
			break
	check(saw_review, "expiry_keeps_review_trace")
	print("CONFINEMENT SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)
