extends SceneTree
## feedback_focus_probe：验证资源投放、当前关注点和段后反馈共享同一份状态。
const SIM = preload("res://sim.gd")
const FOCUS = preload("res://focus_system.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("FF PASS | ", label)
	else:
		failures.append(label)
		printerr("FF FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var sim := SIM.new()
	sim.new_game(20261117)
	var focus: Dictionary = sim.focus_view()
	var brief: Dictionary = sim.resource_brief()
	check(not focus.is_empty(), "initial_focus_exists")
	check(str(focus.get("title", "")) != "" and str(focus.get("next_action", "")) != "", "focus_has_actionable_copy")
	check(int(brief.get("population", 0)) >= 1, "resource_brief_has_population")
	check(brief.has("food_need") and brief.has("water_need"), "resource_brief_has_segment_need")
	check(brief.has("food_runway") and brief.has("water_runway"), "resource_brief_has_runway")
	check(sim.state.has("initial_stock") and not (sim.state.initial_stock as Dictionary).is_empty(), "initial_stock_is_recorded")

	# 生存断点必须压过普通认知焦点。
	var focus_rule := FOCUS.new()
	var critical_state := {
		"residents": [{"id":"a", "dead":false, "sick":true, "fatigue":80, "trust":20, "unmet":2}],
		"stock": {"food":0, "water":0}, "unserved":1, "systems":{"emergence":{"events":[]}},
		"reliability":80, "phase":"planning", "turn":0,
	}
	var critical: Dictionary = focus_rule.snapshot(critical_state)
	check(str(critical.get("id", "")) == "survival", "survival_focus_has_priority")
	check(int(critical.get("priority", 0)) >= 88, "survival_focus_priority_visible")

	var result: Dictionary = sim.execute(sim.default_board())
	check(bool(result.get("ok", false)), "segment_executes")
	var feedback: Dictionary = sim.feedback_view()
	check(not feedback.is_empty(), "segment_feedback_exists")
	check(feedback.has("stock_before") and feedback.has("stock_after"), "feedback_has_stock_snapshots")
	check(feedback.has("stock_delta") and feedback.has("outputs"), "feedback_has_delta_and_outputs")
	check(feedback.has("survival") and feedback.has("mental"), "feedback_has_survival_and_mental")
	check((feedback.get("focus", {}) as Dictionary).has("next_action"), "feedback_has_next_focus")
	check(str(feedback.get("headline", "")).contains("下一步"), "feedback_headline_points_forward")

	print("FF SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)
