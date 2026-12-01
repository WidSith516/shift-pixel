extends SceneTree
## 渲染真 3D 图谱：四维主导 × 2 状态 + 生长序列 + 多角度。

const LAYOUT = preload("res://psyche_graph_3d.gd")
const VIEW = preload("res://psyche_graph_3d_view.gd")

const W := 900
const H := 620

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		print("G3_RENDER skipped: headless")
		quit(0)
		return
	root.size = Vector2i(W, H)

	var vp := SubViewport.new()
	vp.size = Vector2i(W, H)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)

	var layout = LAYOUT.new()
	var dims := [
		{"i": 0, "id": "m3_memory"},
		{"i": 1, "id": "m3_defense"},
		{"i": 2, "id": "m3_impulse"},
		{"i": 3, "id": "m3_relation"},
	]

	for d in dims:
		for st in ["calm", "tense"]:
			var view = VIEW.new()
			vp.add_child(view)
			await process_frame
			view.build(layout.build(_data(int(d["i"]), st)))
			view.set_autorotate(false)
			view.autorotate = false
			for i in range(45):
				await process_frame
			_emit("%s_%s" % [d["id"], st], vp.get_texture().get_image())
			vp.remove_child(view)
			view.queue_free()
			await process_frame

	# 生长序列
	for i in range(5):
		var view2 = VIEW.new()
		vp.add_child(view2)
		await process_frame
		view2.build(layout.build(_data(1, "calm")))
		view2.set_autorotate(false)
		for k in range(i * 12 + 2):
			await process_frame
		_emit("growth_%d" % i, vp.get_texture().get_image())
		vp.remove_child(view2)
		view2.queue_free()
		await process_frame

	# 多角度（证明真的是 3D）
	for ang in [0.0, 1.0, 2.0, 3.1]:
		var view3 = VIEW.new()
		vp.add_child(view3)
		await process_frame
		view3.build(layout.build(_data(3, "calm")))
		view3.set_autorotate(false)
		view3.cube_root.rotation.y = ang
		for i in range(40):
			await process_frame
		_emit("angle_%d" % int(round(ang * 100.0)), vp.get_texture().get_image())
		vp.remove_child(view3)
		view3.queue_free()
		await process_frame

	print("G3_RENDER done")
	quit(0)


func _data(dom: int, state: String) -> Dictionary:
	var ev: Array = []
	for i in range(9):
		var dim: int = dom if i < 6 else (i % 4)
		ev.append({"id": "ev_%d" % i, "dim": dim, "weight": 0.5 + 0.07 * float(i % 4),
			"age": float(i) / 9.0, "label": "经历 %d" % i})
	var defs: Array = []
	for i in range(3 if state == "tense" else 2):
		defs.append({"id": "def_%d" % i, "dim": dom, "intensity": 0.85 if state == "tense" else 0.45,
			"label": "防御 %d" % i})
	var rels: Array = []
	for i in range(3):
		rels.append({"id": "rel_%d" % i, "dim_a": dom, "dim_b": (dom + 1 + i) % 4,
			"weight": 0.6, "label": "关系 %d" % i})
	var region: Array = [0.3, 0.3, 0.3, 0.3]
	region[dom] = 1.0
	return {"dimensions": region, "evidence": ev, "defenses": defs, "relations": rels}


func _emit(key: String, img: Image) -> void:
	if img == null:
		return
	var png := img.save_png_to_buffer()
	print("G3PNG %s %d bytes" % [key, png.size()])
	print("PAYLOAD " + key + " " + Marshalls.raw_to_base64(png))