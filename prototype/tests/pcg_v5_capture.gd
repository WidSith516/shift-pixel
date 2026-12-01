extends SceneTree
const GEN = preload("res://room_graph_generator_v5.gd")
const VAL = preload("res://room_graph_validator_v5.gd")
const VIEW = preload("res://graybox_3d_view.gd")

var viewport: SubViewport
var root_control: Control
var view
var info: Label

func _initialize() -> void:
	call_deferred("run")

func frames(count: int = 8) -> void:
	for i in range(count):
		await process_frame
	await RenderingServer.frame_post_draw

func capture(label: String) -> void:
	var image := viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	print("PNG_BEGIN " + label)
	print(Marshalls.raw_to_base64(image.save_png_to_buffer()))
	print("PNG_END " + label)

func run() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(1600, 1000)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	root_control = Control.new()
	root_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	viewport.add_child(root_control)
	var bg := ColorRect.new()
	bg.color = Color("091116")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_control.add_child(bg)
	var header := ColorRect.new()
	header.color = Color("0b151b")
	header.position = Vector2(0, 0)
	header.size = Vector2(1600, 82)
	root_control.add_child(header)
	var title := Label.new()
	title.position = Vector2(28, 15)
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color("e7c27c"))
	title.text = "SHIFT / 第一律 Seed 房间变体 · v5 证据捕获"
	root_control.add_child(title)
	info = Label.new()
	info.position = Vector2(30, 50)
	info.add_theme_font_size_override("font_size", 13)
	info.add_theme_color_override("font_color", Color("b7cbc4"))
	root_control.add_child(info)
	view = VIEW.new()
	view.position = Vector2(0, 82)
	view.size = Vector2(1600, 918)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.offset_top = 82
	root_control.add_child(view)
	var seeds := [20261108, 20261109]
	for seed in seeds:
		var gen = GEN.new()
		var val = VAL.new()
		var manifest: Dictionary = gen.generate_versioned(seed)
		var diagnostics: Array = val.validate(manifest)
		var rooms := manifest.get("rooms", []) as Array
		var organic := 0
		for room in rooms:
			var d: Dictionary = room
			var rect: Array = d.get("rect", [])
			var cells: Array = d.get("cells", [])
			if rect.size() == 4 and cells.size() < int(round(float(rect[2]) / 0.5)) * int(round(float(rect[3]) / 0.5)):
				organic += 1
		var variant_count := 0
		for obstacle in manifest.get("obstacles", []):
			if int((obstacle as Dictionary).get("variant", 0)) >= 0:
				variant_count += 1
		info.text = "Seed %d  ·  generator=%s  ·  rooms=%d  ·  organic=%d/%d  ·  furniture_variants=%d  ·  diagnostics=%d  ·  v5 only" % [seed, str(manifest.get("generator_version", "")), rooms.size(), organic, rooms.size(), variant_count, diagnostics.size()]
		view.draw_graph(manifest)
		view.set_camera_preset("iso")
		view.set_floor(1, true)
		await frames(10)
		capture("v5_seed_%d_floor1" % seed)
		view.set_floor(2, true)
		await frames(8)
		capture("v5_seed_%d_floor2" % seed)
		view.set_floor(1, false)
		await frames(8)
		capture("v5_seed_%d_cutaway" % seed)
	print("PCG_V5_CAPTURE_COMPLETE")
	quit(0)
