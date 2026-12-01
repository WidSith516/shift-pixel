extends SceneTree
## 体素图谱渲染：四维度主色 × 两状态 + 生长序列 + 层叠对比。
## 走真实路径（psyche_fractal_view → shader），所以也验了 palette 注入。

const VIEW = preload("res://psyche_fractal_view.gd")
const SPEC = preload("res://psyche_graph_spec.gd")

const W := 900
const H := 600

const DIMS := [
	{"i": 0, "id": "d_memory", "name": "记忆主导", "region": [1.0, 0.30, 0.35, 0.30]},
	{"i": 1, "id": "d_defense", "name": "防御主导", "region": [0.30, 1.0, 0.45, 0.35]},
	{"i": 2, "id": "d_impulse", "name": "冲动主导", "region": [0.30, 0.40, 1.0, 0.30]},
	{"i": 3, "id": "d_relation", "name": "关系主导", "region": [0.35, 0.30, 0.30, 1.0]},
]

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		print("VG_RENDER skipped: headless")
		quit(0)
		return
	root.size = Vector2i(W, H)

	var vp := SubViewport.new()
	vp.size = Vector2i(W, H)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var view = VIEW.new()
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vp.add_child(view)
	for i in range(4):
		await process_frame

	# 四维度主导 × 两状态
	for d in DIMS:
		for st in ["calm", "tense"]:
			var reg: Array = (d["region"] as Array).duplicate()
			# 紧绷：把主导区再抬高、其他压低；唤起拉满
			if st == "tense":
				for k in range(4):
					reg[k] = minf(1.0, float(reg[k]) * (1.0 if k == int(d["i"]) else 0.5))
			view.depth_mix = 0.55
			var spec = SPEC.new()
			view.apply_graph(spec.build(_data_for_dom(int(d["i"]), reg, st)))
			for i in range(40):
				await process_frame
			_emit("%s_%s" % [d["id"], st], vp.get_texture().get_image())

	# 生长序列：关系核，growth 从 0 长满
	for i in range(5):
		view.apply_graph(SPEC.new().build(_data_for_dom(3, [0.5, 0.45, 0.4, 1.0], "calm")))
		var frames := i * 7
		for k in range(frames + 1):
			await process_frame
		_emit("growth_%d" % i, vp.get_texture().get_image())

	# 层叠对比：depth_mix 0 / 0.55 / 1.0
	for mix_v in [0.0, 0.55, 1.0]:
		view.depth_mix = mix_v
		view.apply_graph(SPEC.new().build(_data_for_dom(1, [0.5, 0.9, 0.5, 0.6], "calm")))
		for i in range(40):
			await process_frame
		_emit("layer_%d" % int(mix_v * 100.0), vp.get_texture().get_image())

	print("VG_RENDER done")
	quit(0)


func _emit(key: String, img: Image) -> void:
	if img == null:
		return
	var png := img.save_png_to_buffer()
	print("VG_PNG %s %d bytes" % [key, png.size()])
	print("PAYLOAD " + key + " " + Marshalls.raw_to_base64(png))


## 造一份"某维度主导"的图数据：同维证据最多、防御压在主导维上
func _data_for_dom(dom: int, region: Array, state: String) -> Dictionary:
	var ev: Array = []
	for i in range(7):
		var dim: int = dom if i < 5 else (i % 4)
		ev.append({"id": "ev_%d" % i, "dim": dim,
			"weight": 0.5 + 0.07 * float(i % 4),
			"age": float(i) / 7.0})
	var defs: Array = []
	for i in range(2 if state == "tense" else 1):
		defs.append({"id": "def_%d" % i, "dim": dom, "intensity": 0.85 if state == "tense" else 0.45})
	var rels: Array = []
	for i in range(2):
		rels.append({"id": "r_%d" % i, "dim_a": dom, "dim_b": (dom + 1 + i) % 4,
			"weight": 0.6})
	return {"dimensions": region, "evidence": ev, "defenses": defs, "relations": rels}
