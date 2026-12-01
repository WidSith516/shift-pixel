extends SceneTree

const FLOW = preload("res://tutorial_flow.gd")
const LOCALE = preload("res://locale_service.gd")
const SCENARIO = preload("res://scenario_library.gd")

var checks := 0
var failures: Array[String] = []

func verify(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("FLOW PASS | ", label)
	else:
		failures.append(label)
		printerr("FLOW FAIL | ", label)

func _initialize() -> void:
	var scenario: Dictionary = SCENARIO.by_id("tutorial_handover")
	verify(not scenario.is_empty(), "scenario_exists")
	verify(SCENARIO.resident_count(scenario) == 6, "fixed_six_residents")
	var flow = FLOW.new()
	flow.configure_mode(true)
	verify(FLOW.CAMPAIGN_STEPS.size() == 22, "twenty_two_campaign_steps")
	verify(flow.mandatory and flow.enabled and flow.step == 0, "mandatory_campaign_initial_state")
	flow.skip()
	verify(flow.enabled and flow.step == 0, "campaign_cannot_skip")
	var expected := [
		"select_person", "inspect_person", "assign", "resources", "open_toolbox", "inspect_facilities",
		"route", "execute", "review_feedback", "inspect_event", "respond_event", "next",
		"open_dispatch", "ack_open_plan", "execute", "review_feedback", "next", "open_dispatch",
		"ack_open_plan", "execute", "inspect_report", "finish_tutorial"
	]
	var order_ok := expected.size() == flow.steps().size()
	for i in range(mini(expected.size(), flow.steps().size())):
		if str(flow.steps()[i].get("event", "")) != expected[i]:
			order_ok = false
	verify(order_ok, "event_sequence_matches_teaching_plan")
	var en = LOCALE.new("user://tutorial_flow_probe_en.cfg")
	en.set_locale("en")
	var table: Dictionary = en.table
	var keys_complete := true
	for i in range(1, flow.steps().size() + 1):
		for suffix in ["title", "body"]:
			var key := "tutorial.campaign.step%02d.%s" % [i, suffix]
			var row: Dictionary = table.get(key, {})
			if str(row.get("zh_CN", "")).is_empty() or str(row.get("en", "")).is_empty():
				keys_complete = false
	verify(keys_complete, "all_campaign_copy_bilingual")
	var conflict_keys := ["tutorial.conflict.label", "tutorial.conflict.situation", "tutorial.conflict.cause", "tutorial.conflict.decision", "tutorial.conflict.source", "tutorial.conflict.limit"]
	for key in conflict_keys:
		var row: Dictionary = table.get(key, {})
		verify(not str(row.get("zh_CN", "")).is_empty() and not str(row.get("en", "")).is_empty(), "bilingual_" + key)
	flow.accept("wrong_event")
	verify(flow.step == 0, "wrong_action_does_not_advance")
	for event_name in expected:
		if event_name == "ack_open_plan":
			var blocked := flow.accept(event_name)
			verify(not blocked, "open_plan_requires_two_changed_people_%d" % flow.step)
			flow.record_assignment("resident_a")
			flow.record_assignment("resident_a")
			verify(not flow.can_advance(), "same_person_does_not_count_twice_%d" % flow.step)
			flow.record_assignment("resident_b")
			verify(flow.accept(event_name), "open_plan_accepts_two_people_%d" % flow.step)
		else:
			verify(flow.accept(event_name), "accept_" + event_name)
	verify(flow.completed and flow.step == 22, "campaign_finishes_after_final_ack")
	print("FLOW SUMMARY | checks=", checks, " failures=", failures.size())
	quit(0 if failures.is_empty() else 1)
