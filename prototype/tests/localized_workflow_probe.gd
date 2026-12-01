extends SceneTree
const SHELL = preload("res://game_shell.gd")
var failures: Array = []
func check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	if not ok:
		failures.append(message)
func find_control(node: Node, type_name: String) -> Node:
	if node.is_class(type_name):
		return node
	for child in node.get_children():
		var result := find_control(child, type_name)
		if result != null:
			return result
	return null
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var shell = SHELL.new()
	root.add_child(shell)
	await process_frame
	shell._close_modal()
	var residents: Array = shell.sim.state.residents
	var system: Dictionary = shell.sim._systems().init_state()
	system.emergence.events = [{"id":"probe_event", "label":"记录", "text":"事实", "a":str(residents[0].id), "b":str(residents[1].id), "severity":0.5, "tension":0.5, "dominant":"conflict"}]
	shell.sim.state["systems"] = system
	shell._show_event_tool()
	await process_frame
	var frame = shell.tool_windows[-1]
	var list: ItemList = find_control(frame.content, "ItemList")
	check(list != null and list.item_count == 1, "event appears in tool")
	list.item_selected.emit(0)
	await process_frame
	var buttons: Array = frame.content.find_children("*", "Button", true, false)
	check(not buttons.is_empty(), "rule responses available")
	if not buttons.is_empty():
		buttons[0].pressed.emit()
		await process_frame
		check(shell.sim.pending_events().is_empty(), "response applied to simulation")
	shell._show_resident_inspector()
	await process_frame
	var inspector = shell.tool_windows[-1]
	var original_id := str(shell.selected_id)
	var task_picker: OptionButton = find_control(inspector.content, "OptionButton")
	check(task_picker != null, "resident task picker exists")
	if task_picker != null:
		task_picker.select(0)
		task_picker.item_selected.emit(0)
		check(str(shell.board.assignments[original_id].task) == "rest", "resident task applied")
	var next_id := str(residents[1].id)
	shell._select_person(next_id)
	await process_frame
	var selected_inspector = shell.tool_windows[-1]
	check(str(selected_inspector.get_meta("resident_id", "")) == next_id, "inspector tracks selected resident")
	var cards: Control = shell.find_child("SituationCards", true, false)
	shell.locale.settings_path = "res://.godot/locale_ui_probe.cfg"
	shell.locale.set_locale("en")
	await process_frame
	check(cards != null and cards.get_child(0).text == "Supply Pressure", "existing card updates on language change")
	print("WORKFLOW SUMMARY | failures=", failures)
	quit(0 if failures.is_empty() else 1)
