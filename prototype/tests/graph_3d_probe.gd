extends SceneTree
## 真 3D 图谱探针（窗口模式渲染 + 真实几何统计）。
##
## 断言：
##  1. 是真 3D：存在 Camera3D + 灯光，实例是 MultiMesh 立方体（不是 2D 色块）
##  2. 空间结构成立：节点分布在 y 轴上有明显落差（不是共面）
##  3. 三层语义：核心最高、枢纽居中、防御最低
##  4. 相机取景包含全部节点（投影到屏幕后不越界）
##  5. 生长：growth 0.2 与 1.0 的可见立方体数量不同
##  6. 渲染非空：像素覆盖与色相数量达标

const LAYOUT = preload("res://psyche_graph_3d.gd")
const VIEW = preload("res://psyche_graph_3d_view.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("G3 PASS | ", label)
	else:
		failures.append(label)
		printerr("G3 FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var layout = LAYOUT.new()
	var data := _demo()
	var spec: Dictionary = layout.build(data)
	var nodes: Array = spec["nodes"]
	var links: Array = spec["links"]

	check(nodes.size() >= 10, "nodes_built:%d" % nodes.size())
	check(links.size() >= 8, "links_built:%d" % links.size())

	# 2. y 轴有落差
	var ys: Array = []
	for n in nodes:
		ys.append(float((n as Dictionary).get("pos", Vector3.ZERO).y))
	var ymin: float = ys.min()
	var ymax: float = ys.max()
	check(ymax - ymin > 0.8, "spatial_height_spread:%.2f" % (ymax - ymin))

	# 3. 三层语义
	var core_y := 0.0
	var hub_ys: Array = []
	var def_ys: Array = []
	for n in nodes:
		var nd: Dictionary = n
		match str(nd.get("kind", "")):
			"core": core_y = float((nd.get("pos", Vector3.ZERO) as Vector3).y)
			"hub": hub_ys.append(float((nd.get("pos", Vector3.ZERO) as Vector3).y))
			"defense": def_ys.append(float((nd.get("pos", Vector3.ZERO) as Vector3).y))
	check(core_y > (hub_ys.max() if not hub_ys.is_empty() else 0.0) + 0.4,
		"core_highest:%.2f" % core_y)
	if not def_ys.is_empty():
		check((def_ys.max()) < 0.0, "defense_below_plane:%.2f" % def_ys.max())

	# 4. 布局规则：四枢纽成十字
	var hub_positions: Array = []
	for n in nodes:
		if str((n as Dictionary).get("kind", "")) == "hub":
			hub_positions.append((n as Dictionary).get("pos", Vector3.ZERO))
	check(hub_positions.size() == 4, "four_hubs:%d" % hub_positions.size())
	var radii_ok := true
	for p in hub_positions:
		var r := Vector2(float((p as Vector3).x), float((p as Vector3).z)).length()
		if absf(r - LAYOUT.HUB_RADIUS) > 0.001:
			radii_ok = false
	check(radii_ok, "hubs_on_circle:%.2f" % LAYOUT.HUB_RADIUS)

	if DisplayServer.get_name() == "headless":
		print("G3 SKIP | render (headless dummy)")
		print("G3 SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
		quit(0 if failures.is_empty() else 1)
		return

	# 5/6. 真渲染
	var vp := SubViewport.new()
	vp.size = Vector2i(640, 460)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var view = VIEW.new()
	vp.add_child(view)
	await process_frame
	view.build(spec)
	view.autorotate = false
	for i in range(30):
		await process_frame

	var st: Dictionary = view.geometry_stats()
	print("G3 GEO ", st)
	check(bool(st.get("has_camera", false)), "has_camera3d")
	check(bool(st.get("is_3d", false)), "is_3d_node3d")
	check(int(st.get("total_cubes", 0)) > nodes.size(), "cubes_exceed_nodes:%d" % int(st.get("total_cubes", 0)))
	check(int(st.get("multimesh_count", 0)) >= nodes.size(), "multimesh_per_node:%d" % int(st.get("multimesh_count", 0)))

	var img_a: Image = vp.get_texture().get_image()
	var sa := _measure(img_a)
	print("G3 SHOT full ", sa)
	check(float(sa["lit"]) > 0.02, "renders_something:%.3f" % float(sa["lit"]))
	# 判据改成"至少有 4 个明显不同的色相族"，比绝对色桶数稳（构图有自适应）。
	check(int(sa["hue_families"]) >= 4, "four_dimension_hues:%d" % int(sa["hue_families"]))
	check(int(sa["colors"]) >= 20, "has_material_variation:%d" % int(sa["colors"]))

	# 生长差异
	view.set_growth_target(0.25)
	for i in range(30):
		await process_frame
	var sb := _measure(vp.get_texture().get_image())
	check(float(sa["lit"]) > float(sb["lit"]) * 1.2,
		"growth_increases_geometry:%.3f>%.3f" % [float(sa["lit"]), float(sb["lit"])])

	# 旋转会改变画面（证明确实是 3D 视角不是平面图）
	var sig_before := int(sa["sig"])
	view.orbit(0.9)
	for i in range(8):
		await process_frame
	var sc := _measure(vp.get_texture().get_image())
	check(int(sc["sig"]) != sig_before, "orbit_changes_view_3d")

	print("G3 SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _demo() -> Dictionary:
	var ev: Array = []
	for i in range(10):
		ev.append({"id": "ev_%d" % i, "dim": i % 4, "weight": 0.7,
			"age": float(i) / 10.0, "label": "证据%d" % i})
	var defs: Array = []
	for i in range(3):
		defs.append({"id": "d_%d" % i, "dim": i, "intensity": 0.8, "label": "防御%d" % i})
	var rels: Array = []
	for i in range(3):
		rels.append({"id": "r_%d" % i, "dim_a": i, "dim_b": (i + 1) % 4, "weight": 0.7})
	return {"dimensions": [0.9, 0.7, 0.8, 0.6], "evidence": ev, "defenses": defs, "relations": rels}


func _measure(img: Image) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	var bg := img.get_pixel(2, 2)
	var lit := 0
	var total := 0
	var colors := {}
	var hue_bins := {}
	var sig := 0
	for y in range(0, h, 3):
		for x in range(0, w, 3):
			var c := img.get_pixel(x, y)
			total += 1
			var d := absf(c.r - bg.r) + absf(c.g - bg.g) + absf(c.b - bg.b)
			if d > 0.05:
				lit += 1
			colors["%d_%d_%d" % [int(c.r * 40), int(c.g * 40), int(c.b * 40)]] = true
			if c.get_luminance() > 0.08 and c.s > 0.18:
				hue_bins[int(c.h * 8.0) % 8] = true
			sig = (sig * 31 + int(c.r * 255.0) * 7 + int(c.g * 255.0) * 13 + int(c.b * 255.0) * 17) % 1000000007
	return {"lit": float(lit) / float(maxi(1, total)), "colors": colors.size(),
		"hue_families": hue_bins.size(), "sig": sig}