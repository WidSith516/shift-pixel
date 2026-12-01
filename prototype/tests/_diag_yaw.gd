extends SceneTree
## 诊断 yaw：打印不同 user_yaw 下的相机位置与截图哈希。

const LAYOUT = preload("res://psyche_root_layout.gd")
const VIEW = preload("res://psyche_root_view.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(0)
		return
	root.size = Vector2i(760, 560)
	var layout = LAYOUT.new()
	var spec: Dictionary = layout.build({"dimensions": [0.6, 0.5, 0.4, 0.5],
		"evidence": [{"id": "e0", "dim": 0, "weight": 0.7, "age": 0.3},
			{"id": "e1", "dim": 2, "weight": 0.6, "age": 0.6}],
		"defenses": [{"id": "d0", "dim": 1, "intensity": 0.8}], "relations": [],
		"factor_weights": {"defence": 0.5, "condition": 0.18, "need": 0.14,
			"boundary": 0.1, "relation": 0.04, "institution": 0.04}})
	var vp := SubViewport.new()
	vp.size = Vector2i(760, 560)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var view = VIEW.new()
	vp.add_child(view)
	await process_frame
	view.build(spec)
	for i in range(30):
		await process_frame
	for ang in [0.0, 0.13, 0.26, -0.26]:
		view.user_yaw = ang
		view._apply_camera(view._cam_center, view._cam_dist)
		for i in range(30):
			await process_frame
		var img: Image = vp.get_texture().get_image()
		var png := img.save_png_to_buffer()
		print("YAW %.2f campos=%s sig=%d" % [ang, str(view.camera.position),
			hash(Marshalls.raw_to_base64(png))])
	quit(0)