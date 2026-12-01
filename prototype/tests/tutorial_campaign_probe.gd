extends SceneTree

const FLOW = preload("res://tutorial_flow.gd")
const ENTRY = preload("res://entry_flow.gd")
const SHELL = preload("res://game_shell.gd")
const SCEN = preload("res://scenario_library.gd")
const LOCALE = preload("res://locale_service.gd")
const FACTORY = preload("res://resident_factory.gd")

var failures: Array[String] = []
var checks := 0

func check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("TUTORIAL PASS | ", label)
	else:
		failures.append(label)
		printerr("TUTORIAL FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scenario: Dictionary = SCEN.by_id("tutorial_handover")
	check(not scenario.is_empty(), "fixed_tutorial_scenario_exists")
	var entry = ENTRY.new()
	root.add_child(entry)
	entry.begin(20261201)
	await process_frame
	check(entry.main_menu.find_child("StartTutorial", true, false) != null, "tutorial_menu_entry")
	entry._on_tutorial_requested()
	await process_frame
	check(entry.title_screen != null and entry.title_screen.tutorial_mode and entry.title_screen.visible, "tutorial_brief_visible")
	check(str(entry.title_screen._selected.get("id", "")) == "tutorial_handover", "fixed_brief_selected")
	check(not entry.title_screen._story_panel.visible, "tutorial_narration_controls_hidden")
	print("PROBE before_factory")
	var factory = FACTORY.new()
	factory.setup(20261201)
	var roster: Array = factory.make_roster(6, 20261201)
	print("PROBE after_roster ", roster.size())
	var payload := {"run_kind":"tutorial", "world_seed":20261201, "scenario":scenario, "roster":roster,
		"starting_supplies":SCEN.starting_supplies(scenario), "objectives":scenario.objectives,
		"narrator":scenario.narrator}
	var shell = SHELL.new()
	print("PROBE shell_created")
	shell.apply_entry_payload(payload)
	print("PROBE payload_applied")
	root.add_child(shell)
	print("PROBE shell_added")
	for i in range(5): await process_frame
	check(shell.tutorial_mode and shell.guide.mandatory and shell.guide.step == 0, "campaign_starts_unskippable")
	shell.guide.skip()
	check(shell.guide.enabled and shell.guide.step == 0, "skip_rejected")
	check(shell.has_tutorial_checkpoint(), "initial_checkpoint_created")
	var p0 := str(shell.sim.state.residents[0].id)
	shell._select_person(p0, true)
	check(shell.guide.step == 1, "resident_selection_advances")
	shell._show_resident_inspector()
	await process_frame
	check(shell.guide.step == 2, "resident_inspector_advances")
	shell._change_task(1)
	check(shell.guide.step == 3, "assignment_advances")
	shell._show_inventory()
	check(shell.guide.step == 4, "inventory_advances")
	shell._close_modal()
	shell._show_management_tool()
	check(shell.guide.step == 5, "facility_management_advances")
	shell._show_dispatch()
	shell._change_route(1)
	check(shell.guide.step == 6, "route_advances")
	for frame in shell.tool_windows.duplicate():
		if is_instance_valid(frame): shell._close_tool_window(frame)
	await process_frame
	shell._begin_segment()
	check(shell.guide.step == 7 and shell.ecology.running, "first_segment_starts")
	if shell.ecology.running:
		shell.ecology.advance(shell.ecology.duration + 1.0)
	for i in range(5): await process_frame
	print("FIRST_SEGMENT step=", shell.guide.step, " phase=", shell.sim.state.phase, " checkpoint=", shell._tutorial_checkpoint_note)
	check(not shell.ecology.running, "first_segment_completes")
	check(shell.guide.step == 7, "report_is_not_auto_skipped")
	check(not shell.sim.state.get("reports", []).is_empty(), "first_segment_produces_report")
	if shell.guide.step == 7 and not shell.sim.state.get("reports", []).is_empty():
		shell.report_list.item_selected.emit(0)
	check(shell.guide.step == 8, "reading_report_advances")
	if shell.guide.step == 8:
		shell._on_event_selected(0)
	check(shell.guide.step == 9, "selecting_fixed_event_advances")
	if shell.guide.step == 9:
		shell._apply_event_response("direct")
	check(shell.guide.step == 10, "responding_to_event_advances")
	if shell.guide.step == 10: shell._next_segment()
	check(shell.guide.step == 11 and shell.sim.state.phase == "planning", "handover_enters_next_planning")
	var snapshot: Dictionary = shell.sim.state.duplicate(true)
	var stock_before: Dictionary = shell.survival.resource.stacks.duplicate(true)
	shell._make_tutorial_checkpoint("probe")
	shell.sim.state["unserved"] = 999
	shell.survival.resource.stacks.clear()
	shell.restore_tutorial_checkpoint()
	check(int(shell.sim.state.get("unserved", -1)) == int(snapshot.get("unserved", -2)), "checkpoint_restores_state")
	check(shell.survival.resource.stacks == stock_before, "checkpoint_restores_resources")
	for step_number in range(1, FLOW.CAMPAIGN_STEPS.size() + 1):
		for suffix in ["title", "body"]:
			var key := "tutorial.campaign.step%02d.%s" % [step_number, suffix]
			var table: Dictionary = LOCALE.new().table
			var row: Dictionary = table.get(key, {})
			check(not str(row.get("zh_CN", "")).is_empty() and not str(row.get("en", "")).is_empty(), "locale_%02d_%s" % [step_number, suffix])
	entry.finish_tutorial(shell)
	await process_frame
	check(entry.visible and entry.title_screen.visible and not entry.title_screen.tutorial_mode, "finish_shows_normal_scenario_picker")
	print("TUTORIAL SUMMARY | checks=", checks, " failures=", failures.size(), " labels=", failures)
	quit(0 if failures.is_empty() else 1)
