extends SceneTree
## 体素资产库探针：块数、包围盒、磨损分布、材质族。
const LIB = preload("res://voxel_asset_library.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("ASSET PASS | ", label)
	else:
		failures.append(label)
		printerr("ASSET FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var specs := [
		{"name": "bed", "parts": LIB.bed(2.0, 1.0, 11, 0.4), "min_blocks": 30,
			"expect": Vector3(2.0, 1.0, 1.0)},
		{"name": "desk", "parts": LIB.desk(1.2, 0.6, 0.75, 12, 0.35), "min_blocks": 30,
			"expect": Vector3(1.2, 0.75, 0.6)},
		{"name": "shelf", "parts": LIB.shelf(1.0, 0.35, 1.8, 13, 0.3), "min_blocks": 30,
			"expect": Vector3(1.0, 1.8, 0.35)},
		{"name": "counter", "parts": LIB.counter(1.6, 0.6, 0.95, 14, 0.45), "min_blocks": 30,
			"expect": Vector3(1.6, 0.95, 0.6)},
		{"name": "storage", "parts": LIB.storage(0.9, 0.5, 1.6, 15, 0.4), "min_blocks": 30,
			"expect": Vector3(0.9, 1.6, 0.5)},
		{"name": "bench", "parts": LIB.bench(1.2, 0.35, 0.45, 16, 0.5), "min_blocks": 30,
			"expect": Vector3(1.2, 0.45, 0.35)},
		{"name": "table", "parts": LIB.table(0.9, 0.9, 0.72, 17, 0.4), "min_blocks": 30,
			"expect": Vector3(0.9, 0.72, 0.9)},
	]

	var families: Dictionary = {}
	for spec in specs:
		var parts: Array = spec.parts
		var name := str(spec.name)
		check(parts.size() >= int(spec.min_blocks), "%s_blocks:%d>=%d" % [name, parts.size(), spec.min_blocks])
		# 包围盒
		var lo := Vector3(INF, INF, INF)
		var hi := Vector3(-INF, -INF, -INF)
		var bad := 0
		var max_wear := 0.0
		var min_wear := 1.0
		for p in parts:
			var c: Vector3 = p.center
			var s: Vector3 = p.size
			if s.x <= 0.0 or s.y <= 0.0 or s.z <= 0.0:
				bad += 1
			lo = Vector3(minf(lo.x, c.x - s.x * 0.5), minf(lo.y, c.y - s.y * 0.5), minf(lo.z, c.z - s.z * 0.5))
			hi = Vector3(maxf(hi.x, c.x + s.x * 0.5), maxf(hi.y, c.y + s.y * 0.5), maxf(hi.z, c.z + s.z * 0.5))
			max_wear = maxf(max_wear, float(p.wear))
			min_wear = minf(min_wear, float(p.wear))
			families[str(p.family)] = true
		var size := hi - lo
		check(bad == 0, "%s_no_degenerate_parts" % name)
		check(lo.y > -0.06 and lo.y < 0.12, "%s_sits_on_floor:%.3f" % [name, lo.y])
		# 尺寸允许 ±0.08 误差
		check(absf(size.x - float(spec.expect.x)) < 0.12, "%s_width:%.2f vs %.2f" % [name, size.x, spec.expect.x])
		check(absf(size.z - float(spec.expect.z)) < 0.12, "%s_depth:%.2f vs %.2f" % [name, size.z, spec.expect.z])
		check(absf(size.y - float(spec.expect.y)) < 0.12, "%s_height:%.2f vs %.2f" % [name, size.y, spec.expect.y])
		# 磨损必须有分布（不是所有块同一个值）
		check(max_wear - min_wear > 0.15, "%s_wear_varies:%.2f-%.2f" % [name, min_wear, max_wear])

	check(families.size() >= 5, "multiple_materials:%d" % families.size())
	check(families.has("wood") and families.has("metal") and families.has("cloth"), "key_materials_present")

	# 确定性
	var a: Array = LIB.bed(2.0, 1.0, 99, 0.4)
	var b: Array = LIB.bed(2.0, 1.0, 99, 0.4)
	var same := true
	for i in range(mini(a.size(), b.size())):
		if (a[i].center as Vector3) != (b[i].center as Vector3):
			same = false
			break
	check(same, "deterministic_by_seed")

	# 参数化：不同长度真的变
	var short_bed: Array = LIB.bed(1.8, 0.9, 1, 0.4)
	var long_bed: Array = LIB.bed(2.2, 1.2, 1, 0.4)
	check(short_bed.size() == long_bed.size(), "same_block_count_different_size")
	var short_w := 0.0
	var long_w := 0.0
	for p in short_bed:
		short_w = maxf(short_w, (p.center as Vector3).x)
	for p in long_bed:
		long_w = maxf(long_w, (p.center as Vector3).x)
	check(long_w > short_w, "parametric_length:%.2f>%.2f" % [long_w, short_w])

	# ── 建筑构件 ──
	var structures := [
		{"name": "door_frame", "parts": LIB.door_frame(1.0, 2.1, 0.12, 21, 0.45), "min": 12},
		{"name": "window_frame", "parts": LIB.window_frame(1.4, 1.2, 0.10, 22, 0.4), "min": 12},
		{"name": "stair_flight", "parts": LIB.stair_flight(8, 2.0, 0.18, 0.28, 23, 0.55), "min": 18},
		{"name": "ceiling_lamp", "parts": LIB.ceiling_lamp(24, 0.25), "min": 6},
		{"name": "pipe_run", "parts": LIB.pipe_run(2.4, 25, 0.4), "min": 12},
		{"name": "vent", "parts": LIB.vent(0.6, 0.35, 26), "min": 10},
	]
	for s in structures:
		var parts: Array = s.parts
		check(parts.size() >= int(s.min), "%s_blocks:%d>=%d" % [s.name, parts.size(), s.min])
		var degenerate := 0
		for pp in parts:
			var sz: Vector3 = pp.size
			if sz.x <= 0.0 or sz.y <= 0.0 or sz.z <= 0.0:
				degenerate += 1
			families[str(pp.family)] = true
		check(degenerate == 0, "%s_no_degenerate" % s.name)

	# ── 生活杂物（资源点视觉载体） ──
	var props := [
		{"name": "bucket", "parts": LIB.bucket(31, 0.5), "min": 8, "resource": "water"},
		{"name": "crate", "parts": LIB.crate(32, 0.45), "min": 12, "resource": "food/parts"},
		{"name": "laundry", "parts": LIB.laundry(33, 0.6), "min": 4, "resource": "cloth"},
		{"name": "paper_stack", "parts": LIB.paper_stack(34, 0.3), "min": 8, "resource": "records"},
		{"name": "toolbox", "parts": LIB.toolbox(35, 0.5), "min": 10, "resource": "tool"},
		{"name": "cup", "parts": LIB.cup(36, 0.4), "min": 5, "resource": "water"},
	]
	for pr in props:
		var parts2: Array = pr.parts
		check(parts2.size() >= int(pr.min), "%s_blocks:%d>=%d" % [pr.name, parts2.size(), pr.min])
		var degenerate2 := 0
		for pp in parts2:
			var sz2: Vector3 = pp.size
			if sz2.x <= 0.0 or sz2.y <= 0.0 or sz2.z <= 0.0:
				degenerate2 += 1
			families[str(pp.family)] = true
		check(degenerate2 == 0, "%s_no_degenerate" % pr.name)

	# ── 头发与体型（体素角色） ──
	var FACTORY = preload("res://resident_factory.gd")
	var f = FACTORY.new()
	f.setup(20261108)
	var roster: Array = f.make_roster(12, 20261108)
	var hair_shapes: Dictionary = {}
	var hair_colors: Dictionary = {}
	var dim_combos: Dictionary = {}
	for person in roster:
		var av: Dictionary = person.avatar
		if av.has("hair") and not (av.hair as Dictionary).is_empty():
			hair_shapes[str(av.hair.shape)] = true
		if av.has("hair_color"):
			hair_colors[str(av.hair_color.id)] = true
		if av.has("body_dims"):
			var key := "%s|%s|%s|%s" % [
				str(av.body_dims.get("shoulder_width", {}).get("id", "")),
				str(av.body_dims.get("hip_width", {}).get("id", "")),
				str(av.body_dims.get("chest_depth", {}).get("id", "")),
				str(av.body_dims.get("limb_girth", {}).get("id", ""))]
			dim_combos[key] = true
	check(hair_shapes.size() >= 4, "hair_shapes_varied:%d" % hair_shapes.size())
	check(hair_colors.size() >= 2, "hair_colors_varied:%d" % hair_colors.size())
	check(dim_combos.size() >= 6, "body_dim_combos:%d" % dim_combos.size())
	# 四维度都在
	var all_dims := true
	for person in roster:
		var av2: Dictionary = person.avatar
		for k in ["shoulder_width", "hip_width", "chest_depth", "limb_girth"]:
			if not (av2.get("body_dims", {}) as Dictionary).has(k):
				all_dims = false
	check(all_dims, "all_four_dims_present")

	var counts := {}
	for spec in specs:
		counts[str(spec.name)] = (spec.parts as Array).size()
	print("ASSET_SUMMARY_JSON ", JSON.stringify({"counts": counts, "families": families.keys()}))
	print("ASSET SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)