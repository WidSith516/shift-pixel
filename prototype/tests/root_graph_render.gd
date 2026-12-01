extends SceneTree
## 渲染根系图谱：六因素权重对比 + 生长 + 点击高亮 + 多角度。
## 同时打印"什么影响了 NPC 判断"的实际权重表。

const LAYOUT = preload("res://psyche_root_layout.gd")
const VIEW = preload("res://psyche_root_view.gd")

const W := 900
const H := 680

const SCENARIOS := [
	{"id": "w_default", "name": "默认权重",
	 "w": {"defence": 0.50, "condition": 0.18, "need": 0.14, "boundary": 0.10, "relation": 0.04, "institution": 0.04}},
	{"id": "w_defence_heavy", "name": "防御主导",
	 "w": {"defence": 0.78, "condition": 0.10, "need": 0.06, "boundary": 0.03, "relation": 0.02, "institution": 0.01}},
	{"id": "w_need_heavy", "name": "需求主导",
	 "w": {"defence": 0.18, "condition": 0.10, "need": 0.56, "boundary": 0.08, "relation": 0.05, "institution": 0.03}},
	{"id": "w_relation_heavy", "name": "关系主导",
	 "w": {"defence": 0.16, "condition": 0.08, "need": 0.10, "boundary": 0.06, "relation": 0.52, "institution": 0.08}},
]

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		print("ROOT_RENDER skipped: headless")
		quit(0)
		return
	root.size = Vector2i(W, H)

	var layout = LAYOUT.new()
	for sc in SCENARIOS:
		var vp := SubViewport.new()
		vp.size = Vector2i(W, H)
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var view = VIEW.new()
		vp.add_child(view)
		await process_frame
		view.build(layout.build(_data(sc["w"])))
		for i in range(45):
			await process_frame
		_emit(str(sc["id"]), vp.get_texture().get_image())

		# 点击核心后的高亮
		if str(sc["id"]) == "w_defence_heavy":
			var crown := Vector3.ZERO
			for n in view.spec.get("nodes", []):
				if str((n as Dictionary).get("kind", "")) == "crown":
					crown = (n as Dictionary).get("pos", Vector3.ZERO)
					break
			var sp: Vector2 = view.camera.unproject_position(crown)
			view._try_pick(sp)
			for i in range(6):
				await process_frame
			_emit("picked_crown", vp.get_texture().get_image())

		vp.get_child(0).queue_free() if vp.get_child_count() > 0 else null
		root.remove_child(vp)
		vp.queue_free()
		await process_frame

	# 生长序列：用 set_growth 强制不同进度
	for i in range(5):
		var vp2 := SubViewport.new()
		vp2.size = Vector2i(W, H)
		vp2.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp2)
		var view2 = VIEW.new()
		vp2.add_child(view2)
		await process_frame
		view2.build(layout.build(_data(SCENARIOS[0]["w"])))
		view2.set_growth(0.25 + 0.1875 * float(i))
		for k in range(4):
			await process_frame
		_emit("growth_%d" % i, vp2.get_texture().get_image())
		root.remove_child(vp2)
		vp2.queue_free()
		await process_frame

	# 多角度（验证固定视角下的小幅可调）
	for ang in [0.0, 0.12, 0.26, -0.26]:
		var vp3 := SubViewport.new()
		vp3.size = Vector2i(W, H)
		vp3.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp3)
		var view3 = VIEW.new()
		vp3.add_child(view3)
		await process_frame
		view3.build(layout.build(_data(SCENARIOS[0]["w"])))
		view3.user_yaw = ang
		view3._apply_camera(view3._cam_center, view3._cam_dist)
		for i in range(50):
			await process_frame
		view3._apply_camera(view3._cam_center, view3._cam_dist)
		for i in range(4):
			await process_frame
		_emit("yaw_%d" % int(round(ang * 100.0)), vp3.get_texture().get_image())
		root.remove_child(vp3)
		vp3.queue_free()
		await process_frame

	# 打印权重表（供文档/HTML 使用）
	for sc2 in SCENARIOS:
		var parts: Array = []
		for f in ["defence", "condition", "need", "boundary", "relation", "institution"]:
			parts.append("%s=%.2f" % [f, float((sc2["w"] as Dictionary).get(f, 0))])
		print("WEIGHTS %s %s" % [str(sc2["id"]), " ".join(parts)])

	print("ROOT_RENDER done")
	quit(0)


func _data(w: Dictionary) -> Dictionary:
	var ev: Array = []
	for i in range(10):
		ev.append({"id": "ev_%d" % i, "dim": i % 4, "weight": 0.55,
			"age": float(i) / 10.0, "label": "经历 %d" % i})
	var defs: Array = [
		{"id": "d0", "dim": 1, "intensity": 0.85, "label": "否认"},
		{"id": "d1", "dim": 2, "intensity": 0.5, "label": "投射"},
	]
	var rels: Array = [
		{"id": "r0", "dim_a": 0, "dim_b": 2, "weight": 0.6, "label": "与某人"},
		{"id": "r1", "dim_a": 1, "dim_b": 3, "weight": 0.45, "label": "与隔壁"},
	]
	return {"dimensions": [0.6, 0.5, 0.4, 0.5], "evidence": ev, "defenses": defs,
		"relations": rels, "factor_weights": w}


func _emit(key: String, img: Image) -> void:
	if img == null:
		return
	var png := img.save_png_to_buffer()
	print("ROOTPNG %s %d" % [key, png.size()])
	print("PAYLOAD " + key + " " + Marshalls.raw_to_base64(png))