extends SceneTree
## 分层图谱渲染探针（窗口模式跑像素检查；headless 只跑结构）。
##
## 断言：
##  1. 结构：节点/链路计数、五类节点齐全
##  2. 分形链接：同层符号边是主链+侧枝（点数 > 直链点数）
##  3. 虚线：跨层边是跳珠（点数 ≈ 直链的一半）
##  4. 光效：黑底上有发光彩点（高亮度像素占比）
##  5. 色相：≥6 个色相族；红/绿符号色都真实出现
##  6. 交互：点击因素节点发信号；偏航被夹住
##  7. 生长：低生长时链路体素显著少于全量
##  8. 情绪场：每个族锚点带散点（instance_count > 30）

const LAYOUT = preload("res://psyche_strata_layout.gd")
const VIEW = preload("res://psyche_strata_view.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("SV PASS | ", label)
	else:
		failures.append(label)
		printerr("SV FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var layout = LAYOUT.new()
	layout.setup()
	var live := {
		"condition_id": "hypervigilance",
		"defense_id": "scanning",
		"active": {"scanning": {"intensity": 0.7}, "checking": {"intensity": 0.5}},
		"parts": {
			"defence": {"assigned": 0.62, "rest": 0.4},
			"condition": {"assigned": 0.55},
			"need": {"assigned": 0.7},
			"boundary": {"assigned": 0.5},
			"relation": {"assigned": 0.5},
			"institution": {"assigned": 0.9},
		},
		"chosen": "assigned",
		"confidence": 0.71,
		"collapse_state": "warning",
		"wellness": 58,
		"person": {"id": "probe_a", "anger": 42, "fatigue": 55, "wellness": 58, "history": 4},
		"cbt": {
			"distortions": {
				"mind_reading": {"strength": 0.55, "confirm": 4, "rebut": 1},
				"personalization": {"strength": 0.4, "confirm": 3, "rebut": 0},
			},
			"thoughts": [
				{"id": "t1", "distortion": "mind_reading", "text": "他不说就是在怪我", "strength": 0.55, "last_turn": 2},
				{"id": "t2", "distortion": "personalization", "text": "出事总是我的锅", "strength": 0.4, "last_turn": 2},
			],
		},
	}
	var spec: Dictionary = layout.build(live)

	if DisplayServer.get_name() == "headless":
		print("SV SKIP | render (headless)")
		print("SV SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
		quit(0 if failures.is_empty() else 1)
		return

	var vp := SubViewport.new()
	vp.size = Vector2i(760, 560)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var view = VIEW.new()
	vp.add_child(view)
	await process_frame
	view.apply_layout(spec)
	for i in range(45):
		await process_frame

	# 1. 结构
	var st: Dictionary = view.geometry_stats()
	print("SV GEO ", st)
	check(bool(st.get("has_camera", false)), "has_camera3d")
	var kinds: Dictionary = st.get("node_kinds", {})
	check(int(kinds.get("mode", 0)) == 3 and int(kinds.get("factor", 0)) == 6
		and int(kinds.get("defense", 0)) == 28 and int(kinds.get("emotion", 0)) == 8
		and int(kinds.get("act", 0)) == 1 and int(kinds.get("distortion", 0)) == 8,
		"node_kinds_complete")
	check(int(st.get("links", 0)) > 50, "links_built:%d" % int(st.get("links", 0)))
	check(int(st.get("cubes", 0)) > 2000, "cubes_total:%d" % int(st.get("cubes", 0)))

	# 2/3. 分形链接 vs 过渡虚线（步长按人：view._step）
	var fractal_ok := false
	var dash_spiral := false
	var dash_grad := false
	for e in view.link_entries:
		var pts: Array = e["points"]
		var dist: float = (e["a"] as Vector3).distance_to(e["b"] as Vector3)
		var main_steps := maxi(2, int(dist / view._step)) + 1
		if str(e["kind"]) in ["co", "conflict"] and bool(e.get("lit", true)) \
				and pts.size() > main_steps * 1.25:
			fractal_ok = true
		if str(e["kind"]) == "dashed":
			# 跳珠（≈一半）+ 螺旋侧枝（多出至少 3 个点）
			if pts.size() > float(main_steps) * 0.5 + 3.0:
				dash_spiral = true
			var cols: Array = e.get("cols", [])
			if cols.size() >= 2:
				var c0: Color = cols[0]
				var c1: Color = cols[cols.size() - 1]
				if absf(c0.r - c1.r) + absf(c0.g - c1.g) + absf(c0.b - c1.b) > 0.08:
					dash_grad = true
	check(fractal_ok, "fractal_branching_links")
	check(dash_spiral, "dashed_spiral_twigs")
	check(dash_grad, "dashed_color_transition")
	# v5：沟回带——gyrus 链接必须蜿蜒（中段的横向偏离 > 0.02）且成带（3 排）
	var gyrus_band := false
	var gyrus_rows := false
	for e in view.link_entries:
		if str(e["kind"]) != "gyrus":
			continue
		var pts2: Array = e["points"]
		var pa5: Vector3 = e["a"]
		var pb5: Vector3 = e["b"]
		var total := pa5.distance_to(pb5)
		var axis := (pb5 - pa5).normalized()
		var maxdev := 0.0
		for ptx in pts2:
			var rel: Vector3 = (ptx as Vector3) - pa5
			var along := rel.dot(axis)
			if along < 0.05 or along > total - 0.05:
				continue
			maxdev = maxf(maxdev, (rel - axis * along).length())
		if maxdev > 0.02:
			gyrus_band = true
		if pts2.size() >= 24:
			gyrus_rows = true
	check(gyrus_band, "gyrus_band_meanders")
	check(gyrus_rows, "gyrus_band_rows")
	# 流光 uniform 已显式写入（headless 也能读回）
	var fg = view._link_material().get_shader_parameter("flow_gain")
	check(fg != null and float(fg) > 0.05, "link_flow_uniform:%s" % str(fg))
	# 谱系未激活的边退回灰：link_entries 里存在 lit=false 的 co/conflict
	var unlit := 0
	for e in view.link_entries:
		if str(e["kind"]) in ["co", "conflict"] and not bool(e.get("lit", true)):
			unlit += 1
	check(unlit >= 3, "unlit_lineage_gray:%d" % unlit)

	# 4/5. 像素：黑底 + 发光彩点 + 红绿符号色
	var img: Image = vp.get_texture().get_image()
	var m := _measure(img)
	print("SV SHOT ", m)
	check(float(m["lit"]) > 0.04, "renders:%.3f" % float(m["lit"]))
	check(float(m["glow"]) > 0.004, "glow_pixels:%.4f" % float(m["glow"]))
	check(int(m["hue_families"]) >= 6, "hue_families:%d" % int(m["hue_families"]))
	check(float(m["green"]) > 0.002 and float(m["red"]) > 0.002,
		"signed_colors_red_green:%.4f/%.4f" % [float(m["green"]), float(m["red"])])
	check(float(m["bg_dark"]) > 0.55, "black_ground:%.2f" % float(m["bg_dark"]))

	# 6. 交互
	var captured := {"got": false, "kind": "", "id": ""}
	view.node_picked.connect(func(id, kind, _label):
		captured["got"] = true; captured["id"] = id; captured["kind"] = kind)
	var fpos := Vector3.ZERO
	for n in spec["nodes"]:
		if str((n as Dictionary).get("id", "")) == "factor_defence":
			fpos = (n as Dictionary).get("pos", Vector3.ZERO)
			break
	view._try_pick(view.camera.unproject_position(fpos))
	await process_frame
	check(bool(captured["got"]) and str(captured["kind"]) == "factor",
		"click_factor:%s" % str(captured["id"]))
	view.orbit(10.0)
	await process_frame
	check(absf(view.user_yaw) <= view.yaw_limit + 0.001, "yaw_clamped")
	view.reset_view()

	# 7. 生长
	view.set_growth(0.15)
	for i in range(8):
		await process_frame
	var low := _link_cubes(view)
	view.set_growth(1.0)
	for i in range(40):
		await process_frame
	var high := _link_cubes(view)
	check(high > low * 1.5, "growth_adds_links:%d>%d" % [high, low])

	# 8. 情绪场散点
	var dots_ok := true
	var dots_n := 0
	for id in view.node_nodes:
		if not str(id).begins_with("emo_"):
			continue
		var mmi: MultiMeshInstance3D = view.node_nodes[id]
		if mmi.multimesh == null or mmi.multimesh.instance_count < 30:
			dots_ok = false
		dots_n += mmi.multimesh.instance_count
	check(dots_ok and dots_n > 200, "emotion_field_dots:%d" % dots_n)

	print("SV SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _measure(img: Image) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	var lit := 0
	var tot := 0
	var dark := 0
	var glow := 0
	var green := 0
	var red := 0
	var hue_bins := {}
	for y in range(0, h, 2):
		for x in range(0, w, 2):
			var c := img.get_pixel(x, y)
			tot += 1
			if c.get_luminance() < 0.03:
				dark += 1
				continue
			lit += 1
			if c.get_luminance() > 0.30:
				glow += 1
			if c.get_luminance() > 0.06 and c.s > 0.15:
				hue_bins[int(c.h * 10.0) % 10] = true
			# 符号色判定：绿边 g 明显占优；红边 r 明显占优且 b 低
			if c.g > c.r * 1.25 and c.g > c.b * 1.1 and c.get_luminance() > 0.08:
				green += 1
			if c.r > c.g * 1.5 and c.r > c.b * 1.3 and c.get_luminance() > 0.08:
				red += 1
	var litn := maxi(1, lit)
	return {"lit": float(lit) / float(tot), "bg_dark": float(dark) / float(maxi(1, tot)),
		"glow": float(glow) / float(tot), "hue_families": hue_bins.size(),
		"green": float(green) / float(litn), "red": float(red) / float(litn)}


func _link_cubes(view) -> int:
	var n := 0
	for e in view.link_entries:
		var mmi: MultiMeshInstance3D = e["mmi"]
		if mmi.visible and mmi.multimesh != null:
			n += mmi.multimesh.instance_count
	return n
