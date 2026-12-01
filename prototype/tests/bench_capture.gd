extends SceneTree
## bench_capture — 设施面板两态出图（可做 / 缺料）
const SIM = preload("res://sim.gd")
const PANEL = preload("res://bench_panel.gd")

func _shot(root: Viewport, tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	print("PAYLOAD %s %s" % [tag, Marshalls.raw_to_base64(img.save_png_to_buffer())])


func _initialize() -> void:
	var root := get_root()
	root.size = Vector2i(980, 620)
	var bg := ColorRect.new()
	bg.color = Color("101820")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)

	var sm = SIM.new()
	sm.new_game(20261119)
	sm._ensure_econ()
	var who := ""
	for p in sm.state.residents:
		if not bool(p.get("dead", false)):
			who = str(p.id)
			break
	var nm := ""
	for p in sm.state.residents:
		if str(p.id) == who:
			nm = str(p.name)

	# ① 可做态
	sm.econ.add_item("ration_pack", 3)
	sm.state.stock["water"] = 12
	var a = PANEL.new()
	root.add_child(a)
	await process_frame
	a.setup(sm, who, 1, "galley", nm)
	a.refresh()
	for i in range(2):
		await process_frame
	await _shot(root, "bench_ok")
	a.queue_free()
	await process_frame

	# ② 缺料 + 工时不足态
	sm.state.stock["water"] = 0
	sm.econ.items["ration_pack"] = 0
	var b = PANEL.new()
	root.add_child(b)
	await process_frame
	b.setup(sm, who, 1, "galley", nm)
	b.refresh()
	for i in range(2):
		await process_frame
	await _shot(root, "bench_short")
	b.queue_free()

	# ③ 不在设施旁
	var c = PANEL.new()
	root.add_child(c)
	await process_frame
	c.setup(sm, who, 4, "purifier", nm)
	c.refresh()
	for i in range(2):
		await process_frame
	await _shot(root, "bench_away")
	quit(0)
