extends SceneTree
## 体素图谱探针（真渲染）。
##
## 验证四条"感觉"诉求，全部落成可量化断言：
##   1. 是体素：格内颜色方差低、跨格方差高（连续笔画会失败）
##   2. 区分色相：输出里至少出现 4 个相隔 ≥ 45° 的色相峰
##   3. 有链路：图里存在成段的同色横向/纵向连通块（L 形走线的证据）
##   4. 有层叠：depth_mix 0 与 1 画面不同；growth 0→1 结构增加

const VIEW = preload("res://psyche_fractal_view.gd")
const SPEC = preload("res://psyche_graph_spec.gd")
const SHADER_PATH := "res://shaders/psyche_voxel_graph.gdshader"

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("VG PASS | ", label)
	else:
		failures.append(label)
		printerr("VG FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var shader: Shader = load(SHADER_PATH)
	check(shader != null, "shader_loads")
	if shader == null:
		print("VG SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
		quit(1)
		return
	var code := String(shader.code)
	var need := ["dim_memory", "dim_defense", "dim_impulse", "dim_relation",
		"grid_cells", "growth", "arousal", "depth_mix", "region"]
	var miss: Array = []
	for u in need:
		if not code.contains("uniform vec4 " + str(u)) and not code.contains("uniform float " + str(u)):
			miss.append(u)
	check(miss.is_empty(), "uniforms_declared:%s" % str(miss))
	check(code.contains("manhattan("), "has_manhattan_link_rule")
	check(code.contains("for (int L = 0; L < 3; L++)"), "has_three_layers")

	if DisplayServer.get_name() == "headless":
		print("VG SKIP | pixel verification (headless dummy renderer)")
		print("VG SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
		quit(0 if failures.is_empty() else 1)
		return

	var vp := SubViewport.new()
	vp.size = Vector2i(600, 400)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var view = VIEW.new()
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vp.add_child(view)
	await process_frame
	check(view.has_shader(), "view_has_shader")

	# 四维都激活，便于测色相（图由规则系统生成）
	view.depth_mix = 0.55
	view.apply_graph(SPEC.new().build(_demo_data()))
	for i in range(40):
		await process_frame
	var img: Image = vp.get_texture().get_image()

	var m := _measure(img, view.grid_cells)
	print("VG MEASURE ", m)

	# 1. 体素：格内方差 vs 跨格方差
	check(float(m["intra_cv"]) < 0.35, "voxel_flat_cells:intra_cv=%.3f" % float(m["intra_cv"]))
	check(float(m["inter_cv"]) > float(m["intra_cv"]) * 1.6,
		"cells_differ:inter=%.3f intra=%.3f" % [float(m["inter_cv"]), float(m["intra_cv"])])

	# 2. 色相：至少 4 个相隔够远的峰
	check(int(m["hue_peaks"]) >= 4, "four_hue_families:%d" % int(m["hue_peaks"]))
	check(float(m["min_hue_gap"]) >= 45.0, "hue_gap:%.0f" % float(m["min_hue_gap"]))

	# 3. 链路：同色连通段（横向/纵向 ≥5 格）
	check(int(m["runs"]) >= 6, "voxel_link_runs:%d" % int(m["runs"]))

	# 4. 层叠与生长
	var before_sig := int(m["sig"])
	view.depth_mix = 0.0
	view.apply_graph(SPEC.new().build(_demo_data()))
	for i in range(30):
		await process_frame
	var flat := _measure(vp.get_texture().get_image(), view.grid_cells)
	check(int(flat["sig"]) != before_sig, "depth_mix_changes_image")

	view.depth_mix = 0.55
	view.apply_graph(SPEC.new().build(_demo_data()))
	await process_frame
	var early := _measure(vp.get_texture().get_image(), view.grid_cells)
	for i in range(40):
		await process_frame
	var late := _measure(vp.get_texture().get_image(), view.grid_cells)
	check(float(late["lit"]) > float(early["lit"]) * 1.2,
		"growth_adds_structure:%.3f->%.3f" % [float(early["lit"]), float(late["lit"])])

	# 可读性区间
	check(float(late["lit"]) > 0.03, "not_too_dark:%.3f" % float(late["lit"]))
	check(float(late["lit"]) < 0.85, "not_flooded:%.3f" % float(late["lit"]))

	print("VG SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _measure(img: Image, grid_cells: float) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	var aspect := float(w) / float(h)
	var gw := int(maxf(4.0, grid_cells))
	var gh := int(maxf(4.0, floor(grid_cells / aspect)))
	var cw := maxf(1.0, float(w) / float(gw))
	var ch := maxf(1.0, float(h) / float(gh))

	# 每格取中心色，算格内方差（在内侧 40% 区域采样，避开格缝）
	var intra_sum := 0.0
	var intra_n := 0
	var cell_colors: Array = []
	for cy in range(gh):
		for cx in range(gw):
			var x0 := int(cx * cw)
			var y0 := int(cy * ch)
			var inner_w := maxf(1.0, cw * 0.42)
			var inner_h := maxf(1.0, ch * 0.42)
			var vals: Array = []
			for sy in range(3):
				for sx in range(3):
					var px := int(x0 + cw * 0.5 + (float(sx) - 1.0) * inner_w * 0.5)
					var py := int(y0 + ch * 0.5 + (float(sy) - 1.0) * inner_h * 0.5)
					px = clampi(px, 0, w - 1)
					py = clampi(py, 0, h - 1)
					vals.append(img.get_pixel(px, py).get_luminance())
			var mean := 0.0
			for v in vals:
				mean += float(v)
			mean /= float(vals.size())
			var var_ := 0.0
			for v in vals:
				var_ += (float(v) - mean) * (float(v) - mean)
			var_ /= float(vals.size())
			if mean > 0.02:
				intra_sum += sqrt(var_) / maxf(mean, 0.001)
				intra_n += 1
			cell_colors.append(img.get_pixel(int(x0 + cw * 0.5), int(y0 + ch * 0.5)))
	var intra_cv := intra_sum / float(maxi(1, intra_n))

	# 跨格方差：格中心亮度的变异系数
	var lum: Array = []
	for c in cell_colors:
		lum.append((c as Color).get_luminance())
	var mean2 := 0.0
	for l in lum:
		mean2 += float(l)
	mean2 /= float(maxi(1, lum.size()))
	var var2 := 0.0
	for l in lum:
		var2 += (float(l) - mean2) * (float(l) - mean2)
	var2 /= float(maxi(1, lum.size()))
	var inter_cv := sqrt(var2) / maxf(mean2, 0.001)

	# 色相直方图（只统计足够亮、足够饱和的格）
	var bins := {}
	var lit := 0
	var total := 0
	for c in cell_colors:
		total += 1
		var col: Color = c
		if col.get_luminance() > 0.06:
			lit += 1
		if col.get_luminance() > 0.055 and col.s > 0.10:
			var hb := int(col.h * 12.0) % 12
			bins[hb] = int(bins.get(hb, 0)) + 1
	var peaks: Array = []
	for k in bins:
		if int(bins[k]) >= 3:
			peaks.append(k)
	peaks.sort()
	# 合并相邻 bin（相隔 1 视为同一族）
	var fam: Array = []
	for k in peaks:
		if fam.is_empty() or int(k) - int(fam[fam.size() - 1]) > 1:
			fam.append(k)
	var gaps: Array = []
	for i in range(fam.size()):
		var a := int(fam[i]) * 30
		var b := int(fam[(i + 1) % fam.size()]) * 30
		var d := (b - a + 360) % 360
		gaps.append(d)
	var min_gap := 360.0
	for g in gaps:
		min_gap = minf(min_gap, float(g))
	if fam.size() <= 1:
		min_gap = 0.0

	# 同色连通段：按格扫，统计 ≥5 格的水平/垂直同色 run
	var runs := 0
	for cy in range(gh):
		var run := 1
		for cx in range(1, gw):
			var c1: Color = img.get_pixel(int((cx - 1) * cw + cw * 0.5), int(cy * ch + ch * 0.5))
			var c2: Color = img.get_pixel(int(cx * cw + cw * 0.5), int(cy * ch + ch * 0.5))
			if c1.get_luminance() > 0.05 and _same_family(c1, c2):
				run += 1
			else:
				if run >= 4:
					runs += 1
				run = 1
		if run >= 4:
			runs += 1
	for cx in range(gw):
		var run2 := 1
		for cy in range(1, gh):
			var c1: Color = img.get_pixel(int(cx * cw + cw * 0.5), int((cy - 1) * ch + ch * 0.5))
			var c2: Color = img.get_pixel(int(cx * cw + cw * 0.5), int(cy * ch + ch * 0.5))
			if c1.get_luminance() > 0.05 and _same_family(c1, c2):
				run2 += 1
			else:
				if run2 >= 4:
					runs += 1
				run2 = 1
		if run2 >= 4:
			runs += 1

	var sig := 0
	for c in cell_colors:
		var col2: Color = c
		sig = (sig * 31 + int(col2.r * 255.0) * 7 + int(col2.g * 255.0) * 13 + int(col2.b * 255.0) * 17) % 1000000007

	return {"intra_cv": intra_cv, "inter_cv": inter_cv, "hue_peaks": fam.size(),
		"min_hue_gap": min_gap, "runs": runs, "lit": float(lit) / float(maxi(1, total)),
		"sig": sig}


func _same_family(a: Color, b: Color) -> bool:
	var dh := absf(a.h - b.h)
	dh = minf(dh, 1.0 - dh)
	return dh < 0.14


## 四维都强的样例：用于测"四色相 + 链路 + 体素"
func _demo_data() -> Dictionary:
	var ev: Array = []
	for i in range(10):
		ev.append({"id": "ev_%d" % i, "dim": i % 4, "weight": 0.7,
			"age": float(i) / 10.0})
	var defs: Array = []
	for i in range(3):
		defs.append({"id": "d_%d" % i, "dim": i, "intensity": 0.8})
	var rels: Array = []
	for i in range(3):
		rels.append({"id": "r_%d" % i, "dim_a": i, "dim_b": (i + 1) % 4, "weight": 0.7})
	return {"dimensions": [0.9, 0.85, 0.9, 0.85], "evidence": ev, "defenses": defs, "relations": rels}
