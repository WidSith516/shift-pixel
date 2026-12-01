extends SceneTree
const LAYOUT = preload("res://psyche_graph_3d.gd")
const VIEW = preload("res://psyche_graph_3d_view.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(0)
		return
	root.size = Vector2i(900, 640)
	var layout = LAYOUT.new()
	var ev: Array = []
	for i in range(10):
		ev.append({"id": "ev_%d" % i, "dim": i % 4, "weight": 0.7, "age": float(i) / 10.0})
	var defs: Array = [{"id": "d_0", "dim": 1, "intensity": 0.8}]
	var rels: Array = [{"id": "r_0", "dim_a": 0, "dim_b": 2, "weight": 0.7}]
	var spec: Dictionary = layout.build({"dimensions": [0.9, 0.7, 0.8, 0.6],
		"evidence": ev, "defenses": defs, "relations": rels})
	var vp := SubViewport.new()
	vp.size = Vector2i(900, 640)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var view = VIEW.new()
	vp.add_child(view)
	await process_frame
	view.build(spec)
	view.autorotate = false
	for i in range(40):
		await process_frame
	view.debug_dump()
	var img: Image = vp.get_texture().get_image()
	var png := img.save_png_to_buffer()
	print("DIAG3D size=%dx%d bytes=%d" % [img.get_width(), img.get_height(), png.size()])
	print("PAYLOAD diag3d " + Marshalls.raw_to_base64(png))
	quit(0)
