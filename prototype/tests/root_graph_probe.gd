extends SceneTree
## 根系布局与渲染探针（真渲染）。
##
## 断言：
##  1. 布局是"向下生长"：所有节点 y < 根冠 y；深度跨度 > 1.5 m
##  2. 主根越深越细：深度 t 越大 size 越小
##  3. 权重 → 粗细：factor 权重高时该主根第一段尺寸更大
##  4. 六条主根方位均分（角度间隔 60°）
##  5. 渲染：有 Camera3D、立方体数 > 节点数、4 个色相族
##  6. 固定视角：yaw 只在 ±limit 内；orbit 超限被夹住
##  7. 交互：picked 信号可被触发（模拟屏幕点击核心）

const LAYOUT = preload("res://psyche_root_layout.gd")
const VIEW = preload("res://psyche_root_view.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("RT PASS | ", label)
	else:
		failures.append(label)
		printerr("RT FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var layout = LAYOUT.new()
	var data := _demo({"defence": 0.5, "condition": 0.18, "need": 0.14,
		"boundary": 0.10, "relation": 0.04, "institution": 0.04})
	var spec: Dictionary = layout.build(data)
	var nodes: Array = spec["nodes"]

	# 1. 向下生长
	var crown_y := 0.0
	var ymin := 9.0
	var ymax := -9.0
	for n in nodes:
		var nd: Dictionary = n
		if str(nd.get("kind", "")) == "crown":
			crown_y = float((nd.get("pos", Vector3.ZERO) as Vector3).y)
		var y := float((nd.get("pos", Vector3.ZERO) as Vector3).y)
		ymin = minf(ymin, y)
		ymax = maxf(ymax, y)
	check(absf(ymax - crown_y) < 0.001, "crown_is_top:%.2f" % crown_y)
	check(crown_y - ymin > 1.5, "depth_span:%.2f" % (crown_y - ymin))

	# 2. 主根越深越细（取 defence 这条）
	var defence_sizes: Array = []
	var defence_y: Array = []
	for n in nodes:
		var nd2: Dictionary = n
		if str(nd2.get("kind", "")) == "main_root" and str(nd2.get("factor", "")) == "defence":
			defence_sizes.append(float(nd2.get("size", 0)))
			defence_y.append(float((nd2.get("pos", Vector3.ZERO) as Vector3).y))
	var taper_ok := true
	for i in range(1, defence_sizes.size()):
		if float(defence_sizes[i]) > float(defence_sizes[i - 1]) + 0.0001:
			taper_ok = false
	var head_sizes: Array = defence_sizes.slice(0, 3)
	check(taper_ok and defence_sizes.size() >= 5, "deeper_is_thinner:%s" % str(head_sizes))

	# 3. 权重影响粗细
	var heavy := layout.build(_demo({"defence": 0.95, "condition": 0.02, "need": 0.02,
		"boundary": 0.01, "relation": 0.01, "institution": 0.01}))
	var light := layout.build(_demo({"defence": 0.02, "condition": 0.5, "need": 0.2,
		"boundary": 0.1, "relation": 0.1, "institution": 0.1}))
	var hs: float = _first_root_size(heavy, "defence")
	var ls: float = _first_root_size(light, "defence")
	check(hs > ls, "weight_drives_thickness:%.3f>%.3f" % [hs, ls])

	# 4. 六条主根方位均分
	var angles: Array = []
	for i in range(6):
		angles.append(layout.factor_angle(i))
	var gaps_ok := true
	for i in range(1, angles.size()):
		var gap: float = float(angles[i]) - float(angles[i - 1])
		if absf(gap - 6.283185307 / 6.0) > 0.01:
			gaps_ok = false
	check(gaps_ok, "factor_sectors_even")

	if DisplayServer.get_name() == "headless":
		print("RT SKIP | render (headless)")
		print("RT SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
		quit(0 if failures.is_empty() else 1)
		return

	# ── 5-8. 真渲染 ──
	var vp := SubViewport.new()
	vp.size = Vector2i(700, 500)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var view = VIEW.new()
	vp.add_child(view)
	await process_frame
	view.build(spec)
	for i in range(40):
		await process_frame

	var st: Dictionary = view.geometry_stats()
	print("RT GEO ", st)
	check(bool(st.get("has_camera", false)), "has_camera3d")
	check(int(st.get("cubes", 0)) > nodes.size(), "cubes_gt_nodes:%d" % int(st.get("cubes", 0)))
	check(int(st.get("links", 0)) > 20, "links_built:%d" % int(st.get("links", 0)))

	var img: Image = vp.get_texture().get_image()
	var m := _measure(img)
	print("RT SHOT ", m)
	check(float(m["lit"]) > 0.03, "renders:%.3f" % float(m["lit"]))
	check(int(m["hue_families"]) >= 3, "hue_families:%d" % int(m["hue_families"]))
	check(float(m["warm_ratio"]) > 0.20 and float(m["cool_ratio"]) > 0.05,
		"warm_cool_both:%.2f/%.2f" % [float(m["warm_ratio"]), float(m["cool_ratio"])])

	# 6. 固定视角
	view.orbit(10.0)
	await process_frame
	check(absf(view.user_yaw) <= view.yaw_limit + 0.001,
		"yaw_clamped:%.3f<=%.3f" % [view.user_yaw, view.yaw_limit])
	view.reset_view()

	# 7. 交互
	var captured := {"got": false, "id": "", "kind": ""}
	view.node_picked.connect(func(id, kind, _label):
		captured["got"] = true
		captured["id"] = id
		captured["kind"] = kind)
	var crown_world := Vector3.ZERO
	for n in spec["nodes"]:
		if str((n as Dictionary).get("kind", "")) == "crown":
			crown_world = (n as Dictionary).get("pos", Vector3.ZERO)
			break
	var sp: Vector2 = view.camera.unproject_position(crown_world)
	view._try_pick(sp)
	await process_frame
	check(bool(captured["got"]), "click_emits_signal")
	check(str(captured["kind"]) == "crown", "click_hits_crown:%s" % str(captured["kind"]))

	# 8. 生长：用"已长出的链路体素数"判断，比可见性可靠
	view.set_growth(0.15)
	for i in range(10):
		await process_frame
	var low_cubes := _count_link_cubes(view)
	view.set_growth(1.0)
	for i in range(40):
		await process_frame
	var high_cubes := _count_link_cubes(view)
	check(high_cubes > low_cubes, "growth_adds_links:%d>%d" % [high_cubes, low_cubes])

	print("RT SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _first_root_size(spec: Dictionary, factor: String) -> float:
	for n in spec["nodes"]:
		var nd: Dictionary = n
		if str(nd.get("kind", "")) == "main_root" and str(nd.get("factor", "")) == factor:
			return float(nd.get("size", 0))
	return 0.0


func _demo(weights: Dictionary) -> Dictionary:
	var ev: Array = []
	for i in range(9):
		ev.append({"id": "ev_%d" % i, "dim": i % 4, "weight": 0.6,
			"age": float(i) / 9.0, "label": "经历 %d" % i})
	var defs: Array = [{"id": "d0", "dim": 1, "intensity": 0.8, "label": "否认"},
		{"id": "d1", "dim": 2, "intensity": 0.5, "label": "投射"}]
	var rels: Array = [{"id": "r0", "dim_a": 0, "dim_b": 2, "weight": 0.6, "label": "与某人"}]
	return {"dimensions": [0.6, 0.5, 0.4, 0.5], "evidence": ev, "defenses": defs,
		"relations": rels, "factor_weights": weights}


func _measure(img: Image) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	var bg := img.get_pixel(2, 2)
	var lit := 0
	var tot := 0
	var hue_bins := {}
	var warm := 0
	var cool := 0
	for y in range(0, h, 3):
		for x in range(0, w, 3):
			var c := img.get_pixel(x, y)
			tot += 1
			var d := absf(c.r - bg.r) + absf(c.g - bg.g) + absf(c.b - bg.b)
			if d > 0.05:
				lit += 1
				if c.r > c.b * 1.12:
					warm += 1
				elif c.b > c.r * 1.08:
					cool += 1
				if c.get_luminance() > 0.08 and c.s > 0.12:
					hue_bins[int(c.h * 10.0) % 10] = true
	return {"lit": float(lit) / float(maxi(1, tot)),
		"hue_families": hue_bins.size(),
		"warm_ratio": float(warm) / float(maxi(1, lit)),
		"cool_ratio": float(cool) / float(maxi(1, lit))}


func _count_link_cubes(view) -> int:
	var n := 0
	for entry in view.link_entries:
		var mmi: MultiMeshInstance3D = entry["mmi"]
		if mmi.visible and mmi.multimesh != null:
			n += mmi.multimesh.instance_count
	return n
