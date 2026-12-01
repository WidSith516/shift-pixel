extends SceneTree
## 主流程界面截图：报告详情（双说法并排）与终局（三段带署名）。
const SIM = preload("res://sim.gd")
const VOICE = preload("res://voice_system.gd")
const SHELL = preload("res://game_shell.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		print("CAPTURE_MAIN skipped: headless")
		quit(0)
		return
	root.size = Vector2i(1600, 1000)

	var voice = VOICE.new()
	voice.setup()

	var sim = SIM.new()
	sim.new_game(20261108)
	if str(sim.state.phase) == "review":
		sim.acknowledge_review()
	sim.execute(sim.default_board())

	var shell = SHELL.new()
	root.add_child(shell)
	# shell._ready() 会 new_game，所以在它之后重新注入我们自己的状态
	shell.sim = sim
	shell.voice = voice
	for i in range(10):
		await process_frame
	if shell.has_method("_close_modal"):
		shell._close_modal()
	if is_instance_valid(shell.guide_bar):
		shell.guide_bar.hide()
	if is_instance_valid(shell.tutorial_overlay):
		shell.tutorial_overlay.hide()

	# 1. 报告详情：找一条带 pair 的报告
	var reports: Array = sim.state.reports
	var target: Dictionary = {}
	for r in reports:
		if str(r.get("pair_id", "")) != "":
			target = r
			break
	if target.is_empty() and reports.size() > 0:
		target = reports[0]
	if not target.is_empty():
		var view_text := ""
		if shell.has_method("_report_view"):
			view_text = shell._report_view(target)
		if view_text == "":
			view_text = "[b]" + str(target.get("source", "")) + "[/b]\n\n" + str(target.get("text", ""))
		var panel := _make_panel(view_text)
		for i in range(6):
			await process_frame
		_emit("report_pair", root.get_texture().get_image())
		panel.queue_free()
		await process_frame

	# 2. 跑完九段后看终局
	var guard := 0
	while not sim.state.finished and guard < 20:
		if str(sim.state.phase) == "review":
			sim.acknowledge_review()
		sim.execute(sim.default_board())
		guard += 1
	if shell.has_method("_show_ending"):
		shell._show_ending()
		for i in range(6):
			await process_frame
		_emit("ending_attributed", root.get_texture().get_image())

	print("CAPTURE_MAIN done")
	quit(0)

func _make_panel(text: String) -> Control:
	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(holder)
	var bg := ColorRect.new()
	bg.color = Color("0b141a")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(bg)
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.text = text
	rt.position = Vector2(60, 50)
	rt.size = Vector2(1480, 900)
	rt.add_theme_font_size_override("normal_font_size", 17)
	holder.add_child(rt)
	return holder

func _emit(name: String, img: Image) -> void:
	var png := img.save_png_to_buffer()
	print("CAPTURE_MAIN %s %d bytes" % [name, png.size()])
	print("PAYLOAD " + name + " " + Marshalls.raw_to_base64(png))