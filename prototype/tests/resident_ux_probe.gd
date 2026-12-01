extends SceneTree
## Exercise the actual resident controls rather than accepting tutorial events directly.
const SHELL = preload("res://game_shell.gd")
const PORTRAIT = preload("res://resident_portrait.gd")
var failures: Array = []
var passes := 0

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("RESIDENT_UX PASS ", label)
	else:
		failures.append(label)
		printerr("RESIDENT_UX FAIL ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = Vector2i(1280, 720)
	var shell = SHELL.new()
	root.add_child(shell)
	for i in range(8):
		await process_frame
	check(shell.modal != null and shell.modal_title == "Guide", "first_entry_opens_single_page_guide")
	shell._close_modal()
	shell.guide.restart()
	await process_frame
	check(shell.resident_rows.size() == shell.sim.state.residents.size(), "roster_has_all_residents")
	var first: Dictionary = shell.sim.state.residents[0]
	var pid := str(first.id)
	var row: Dictionary = shell.resident_rows[pid]
	check(row.get("portrait") is PORTRAIT, "roster_has_pixel_portrait")
	var portrait = row.portrait
	var signature: String = portrait.visual_signature()
	var altered: Dictionary = first.duplicate(true)
	altered["fatigue"] = 100
	altered["trust"] = 0
	altered["psyche"] = {"condition_id": "different"}
	portrait.set_person(altered)
	check(portrait.visual_signature() == signature, "portrait_ignores_hidden_or_transient_state")
	portrait.set_person(first)
	var roster_button: Button = row.button
	roster_button.pressed.emit()
	for i in range(4):
		await process_frame
	check(shell.selected_id == pid, "roster_selects_resident")
	check(shell.guide.step == 1, "real_selection_advances_guide")
	check(shell.tutorial_overlay._find_target(shell, "轮盘安排") != null, "guide_highlights_visible_wheel_action")
	check(shell.world.preview_floor == shell.world._actor_floor(pid), "roster_focuses_correct_floor")
	check(shell.wheel_requested and shell.wheel_person_id == pid, "wheel_targets_selected_resident")
	check(shell.resident_wheel.visible, "wheel_visible_on_focused_resident")
	check(shell.resident_wheel.buttons.has("assign") and not shell.resident_wheel.buttons.assign.disabled, "assignment_available_in_planning")
	check(shell.resident_wheel.buttons.has("talk") and shell.resident_wheel.buttons.talk.disabled == (not shell._actor_room_id(pid) in ["interview_a", "interview_b"] or shell.sim.hours_left(pid,4)<1), "talk_respects_location_and_hours")
	var wheel=shell.resident_wheel
	var assign:Button=wheel.buttons.assign
	var assign_target:=assign.position+assign.size*0.5
	wheel.begin_drag(wheel.center)
	wheel.update_drag(assign_target)
	check(wheel.submenu and wheel.task_buttons.size()==shell.sim.TASK_ORDER.size(), "drag_assign_expands_secondary_task_ring")
	check(shell.tutorial_overlay._find_target(shell,"行为选项")!=null, "guide_highlights_secondary_behavior_ring")
	var water_button:Button=wheel.task_buttons["water"]
	var water_target:=water_button.position+water_button.size*0.5
	wheel.update_drag(water_target)
	check(str(wheel.center_label.text).contains("看水") or str(wheel.center_label.text).to_lower().contains("water"), "drag_preview_names_behavior")
	check(wheel.center_label.visible, "drag_target_label_visible")
	wheel.end_drag(water_target)
	await process_frame
	check(str(shell.board.assignments[pid].task)=="water", "drag_release_commits_task_to_resident")
	check(shell.guide.step==2, "drag_task_advances_tutorial")
	check(not wheel.submenu and not wheel.visible, "task_commit_closes_both_rings")
	var previous_task:=str(shell.board.assignments[pid].task)
	wheel.show()
	wheel.set_wheel_anchor(wheel.actor_point,shell.world.size)
	wheel.begin_drag(wheel.center)
	wheel.update_drag(assign_target)
	wheel.end_drag(wheel.center)
	check(not wheel.submenu and not wheel.center_label.visible and str(shell.board.assignments[pid].task)==previous_task, "release_outside_secondary_ring_cancels")
	var pointer_origin:Vector2=world_anchor(shell.world,pid)
	var press:=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true;press.position=pointer_origin
	shell.world._gui_input(press)
	var actual_wheel=shell.resident_wheel
	var assign_center:Vector2=actual_wheel.buttons.assign.position+actual_wheel.buttons.assign.size*0.5
	var assign_pointer:Vector2=pointer_origin+(assign_center-actual_wheel.center)
	var motion:=InputEventMouseMotion.new();motion.position=shell.world.get_global_transform_with_canvas()*assign_pointer
	shell.world._input(motion)
	check(actual_wheel.submenu,"scene_pointer_drag_opens_task_ring")
	var rest_center:Vector2=actual_wheel.task_buttons["rest"].position+actual_wheel.task_buttons["rest"].size*0.5
	var rest_pointer:Vector2=pointer_origin+(rest_center-actual_wheel.center)
	var motion2:=InputEventMouseMotion.new();motion2.position=shell.world.get_global_transform_with_canvas()*rest_pointer
	shell.world._input(motion2)
	var release:=InputEventMouseButton.new();release.button_index=MOUSE_BUTTON_LEFT;release.pressed=false;release.position=shell.world.get_global_transform_with_canvas()*rest_pointer
	shell.world._input(release)
	await process_frame
	check(str(shell.board.assignments[pid].task)=="rest","scene_pointer_release_commits_task")
	shell._open_resident_wheel(pid)
	shell._resident_wheel_action("record")
	await process_frame
	var inspector: Control = null
	for window in shell.tool_windows:
		if is_instance_valid(window) and str(window.get_meta("tool_id", "")) == "resident_inspector":
			inspector = window
	check(inspector != null, "wheel_record_opens_resident_inspector")
	var dispatch := _find_tag(inspector, "打开调度") if inspector != null else null
	check(dispatch is Button, "dispatch_entry_available")
	if dispatch is Button:
		(dispatch as Button).pressed.emit()
		await process_frame
		var route := _find_tag(shell.modal, "调度里的领取窗口") if shell.modal != null else null
		check(route is OptionButton, "collection_window_target_available")
		if route is OptionButton:
			var route_control := route as OptionButton
			var route_index := (route_control.selected + 1) % route_control.item_count
			route_control.select(route_index)
			route_control.item_selected.emit(route_index)
			await process_frame
			check(shell.guide.step == 3, "real_collection_window_advances_guide")
		shell._close_modal()
	var previous: String = str(shell.board.assignments[pid].task)
	shell.sim.state.phase = "review"
	shell._open_resident_wheel(pid)
	shell._update_resident_wheel()
	check(shell.resident_wheel.buttons.assign.disabled, "assignment_disabled_during_review")
	shell._resident_wheel_action("assign")
	check(shell.board.assignments[pid].task == previous, "disabled_assignment_does_not_mutate_board")
	shell.sim._survival_res = null
	shell.sim.state.stock["food"] = 0
	shell.sim.state.stock["water"] = 0
	shell.sim.state.recorded_stock["food"] = 0
	shell.sim.state.recorded_stock["water"] = 0
	shell._refresh_focus_panel()
	var critical_focus: Dictionary = shell.sim.focus_view()
	check(shell.focus_panel.visible and str(critical_focus.get("id", "")) == "survival", "critical_supply_warning_remains_visible")
	shell._show_resident_guide()
	await process_frame
	check(is_instance_valid(shell.modal) and shell.modal_title != "", "guide_reopens_as_page")
	var images := _count_images(shell.modal)
	check(images == 1, "guide_has_single_image_player:%d" % images)
	check(shell.ux_guide_timer != null and shell.ux_guide_timer.time_left > 0.0, "guide_autoplays_frames")
	check(shell.ux_guide_frame == 0, "guide_starts_on_context_frame")
	shell._step_ux_guide(3)
	var wheel_caption:=str(shell.ux_guide_caption.text).to_lower()
	check(shell.ux_guide_frame == 3 and (wheel_caption.contains("二级") or wheel_caption.contains("task")), "guide_manual_next_shows_secondary_ring")
	shell._close_modal()
	shell.sim.state.phase = "planning"
	shell._new_run(20261129)
	await process_frame
	check(shell.resident_rows.size() == shell.sim.state.residents.size(), "new_run_rebuilds_roster")
	var correct_roster := true
	for resident in shell.sim.state.residents:
		if not shell.resident_rows.has(str(resident.id)):
			correct_roster = false
	check(correct_roster, "new_run_roster_matches_simulation")
	check(shell.tool_windows.is_empty(), "new_run_closes_stale_inspectors")
	print("RESIDENT_UX SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)

func world_anchor(world:Control,pid:String)->Vector2:
	var projected:Dictionary=world.actor_screen_point(pid)
	return projected.get("position",Vector2.ZERO)

func _find_tag(node: Node, id: String) -> Control:
	if node is Control and str(node.get_meta("tutorial_id", "")) == id:
		return node
	for child in node.get_children():
		var found := _find_tag(child, id)
		if found != null:
			return found
	return null

func _find_assignment(node: Node) -> OptionButton:
	if node is OptionButton and str(node.get_meta("tutorial_id", "")) == "主要安排":
		return node
	for child in node.get_children():
		var result := _find_assignment(child)
		if result != null:
			return result
	return null

func _count_images(node: Node) -> int:
	var total := 1 if node is TextureRect and (node as TextureRect).texture != null else 0
	for child in node.get_children():
		total += _count_images(child)
	return total
