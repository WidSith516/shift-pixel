extends SceneTree
## Reproducible visual acceptance capture for an event card with a provenance-linked resident quote.
const SHELL = preload("res://game_shell.gd")
const SIM = preload("res://sim.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = Vector2i(1280, 720)
	var sim = SIM.new()
	sim.new_game(20261121)
	sim.state.stock["water"] = 0
	sim.state.stock["food"] = 0
	sim.execute(sim.default_board())
	var shell = SHELL.new()
	root.add_child(shell)
	await process_frame
	shell.sim = sim
	shell.board = sim.default_board()
	await process_frame
	shell._refresh_all()
	await process_frame
	if shell.has_method("_close_modal"):
		shell._close_modal()
	if is_instance_valid(shell.guide_bar):
		shell.guide_bar.hide()
	if is_instance_valid(shell.tutorial_overlay):
		shell.tutorial_overlay.hide()
	if shell.main_tabs != null:
		shell.main_tabs.current_tab = 2
	shell._refresh_events_tab()
	await process_frame
	var events: Array = sim.pending_events()
	var selected_index := -1
	var event: Dictionary = {}
	for i in range(events.size()):
		var candidate: Dictionary = events[i]
		if str(candidate.get("template", "")) == "world_water":
			selected_index = i
			event = candidate
			break
	if selected_index < 0:
		printerr("CONTENT_CAPTURE_FAIL no world_water event")
		quit(1)
		return
	var person_id := str(event.get("a", ""))
	var turn := int(event.get("report_turn", -1))
	var name := str(sim.resident(person_id).get("name", "居民"))
	sim.state.reports.append({
		"source": name + " / 正式访谈",
		"kind": "self",
		"speaker_kind": "resident",
		"text": "这段水没有送到我手里。",
		"people": [person_id],
		"basis": "访谈笔录；对象已实际到达访谈房间",
		"limit": "只覆盖本次交流。",
		"turn": turn,
	})
	shell._refresh_events_tab()
	await process_frame
	shell.event_list.select(selected_index)
	shell._on_event_selected(selected_index)
	await process_frame
	await process_frame
	if shell.event_detail.get_line_count() > 0:
		shell.event_detail.scroll_to_line(shell.event_detail.get_line_count() - 1)
	await process_frame
	print("CONTENT_CAPTURE_EVENT ", str(event.get("label", "")), " / quote linked=", shell.event_detail.text.contains("这段水没有送到我手里。"))
	print("PAYLOAD event_card " + Marshalls.raw_to_base64(root.get_texture().get_image().save_png_to_buffer()))
	quit(0)
