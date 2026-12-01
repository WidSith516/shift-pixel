extends SceneTree
## pcg_v4_probe — 无轮廓自由生长房间图：生成 → 三重连通验证 → 形态断言。
## 断言：
##  1. 8 个种子全部零诊断（门图 BFS / 双层寻路网格 / 楼梯对齐 / 无重叠 / 不堵门）
##  2. 每层房间都真实存在：一层 12 功能房 + 二层 8 卧室 + 2 门槛厅
##  3. 自由形态：房间总面积 / 包围盒面积 明显小于 1（不是填满矩形），且跨种子形状不同
##  4. 楼梯把两层缝起来：一层中庭能寻路到二层任意卧室（经楼梯 portal）
##  5. 确定性：同种子两次生成 canonical_json 相同

const GEN = preload("res://room_graph_generator_v4.gd")
const VAL = preload("res://room_graph_validator_v4.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("PV4 PASS | ", label)
	else:
		failures.append(label)
		printerr("PV4 FAIL | ", label)

func _initialize() -> void:
	run()

func run() -> void:
	var gen = GEN.new()
	var val = VAL.new()
	var shapes: Array = []
	var all_ok := true
	var diag_sample := ""
	for seed_i in range(8):
		var sd := 1000 + seed_i * 7717
		var m: Dictionary = gen.generate_versioned(sd)
		var diags: Array = val.validate(m)
		if not diags.is_empty():
			all_ok = false
			if diag_sample == "":
				diag_sample = str(sd) + ":" + str(diags.slice(0, 4))
		# 房间计数
		var f1 := 0
		var f2b := 0
		var f2h := 0
		var area := 0.0
		for r in m.get("rooms", []):
			var rd: Dictionary = r
			var fl := int(rd.get("floor", 0))
			if fl == 1:
				f1 += 1
			elif str(rd.get("archetype", "")) == "bedroom":
				f2b += 1
			else:
				f2h += 1
			area += float(rd.get("area_m2", 0.0))
		if seed_i == 0:
			check(f1 >= 11, "floor1_rooms:%d" % f1)
			check(f2b == 8, "floor2_bedrooms:%d" % f2b)
			check(f2h >= 2, "floor2_halls:%d" % f2h)
			check((m.get("stairs", []) as Array).size() >= 2, "stairs_two")
		# 形状指纹：包围盒填充率
		var shell := val.as_rect((m.get("shell", {}) as Dictionary).get("rect", []))
		var fill := area / maxf(shell.size.x * shell.size.y, 1.0)
		shapes.append(fill)
		if seed_i == 0:
			check(fill < 0.85, "free_form_not_rectangle:%.2f" % fill)
	check(all_ok, "all_seeds_zero_diagnostics%s" % ("" if all_ok else " sample=" + diag_sample))
	var spread := 0.0
	var mean := 0.0
	for s in shapes:
		mean += float(s)
	mean /= maxf(float(shapes.size()), 1.0)
	for s in shapes:
		spread = maxf(spread, absf(float(s) - mean))
	check(spread > 0.03, "seed_morphs_differ:%.3f" % spread)
	# 跨层寻路：一层中庭 → 楼梯 portal（一层）→ 二层 portal → 卧室中心（各层网格 + portal 对齐）
	var m2: Dictionary = gen.generate_versioned(4242)
	var rmap: Dictionary = val.room_map(m2)
	var grid1 = val.build_grid(m2, 1, "all", ["*"])
	var grid2 = val.build_grid(m2, 2, "all", ["*"])
	var court: Rect2 = val.as_rect((rmap.get("common_court", {}) as Dictionary).get("rect", []))
	var cross_ok := false
	for st in m2.get("stairs", []):
		var std: Dictionary = st
		var p1: Rect2 = Rect2()
		var p2: Rect2 = Rect2()
		for portal in std.get("portals", []):
			var pd: Dictionary = portal
			if int(pd.get("floor", 0)) == 1:
				p1 = val.as_rect(pd.get("rect", []))
			else:
				p2 = val.as_rect(pd.get("rect", []))
		if p1.size.x <= 0.0 or p2.size.x <= 0.0:
			continue
		var to_stair: PackedVector2Array = val.grid_path(grid1, court.get_center(), p1.get_center())
		if to_stair.size() < 2:
			continue
		for rid in rmap:
			var rd2: Dictionary = rmap[rid]
			if str(rd2.get("archetype", "")) != "bedroom":
				continue
			var brect: Rect2 = val.as_rect(rd2.get("rect", []))
			var on_f2: PackedVector2Array = val.grid_path(grid2, p2.get_center(), brect.get_center())
			if on_f2.size() >= 2:
				cross_ok = true
				break
		if cross_ok:
			break
	check(cross_ok, "stair_connects_f1_to_bedroom")
	# 确定性
	var a := gen.generate_versioned(99)
	var b := gen.generate_versioned(99)
	check(gen.canonical_json(a) == gen.canonical_json(b), "deterministic")
	# 构型变化：家具种类/数量/装饰层
	var m99: Dictionary = a
	var kinds := {}
	var ob_total := 0
	for ob in m99.get("obstacles", []):
		kinds[str((ob as Dictionary).get("kind", ""))] = true
		ob_total += 1
	var decor_rug := 0
	var decor_band := 0
	for dc in m99.get("decor", []):
		if str((dc as Dictionary).get("kind", "")) == "rug":
			decor_rug += 1
		if str((dc as Dictionary).get("kind", "")) == "band":
			decor_band += 1
	check(ob_total >= 55, "furniture_count:%d" % ob_total)
	check(kinds.size() >= 12, "furniture_kinds:%d" % kinds.size())
	for need_kind in ["bed", "table", "shelf", "counter", "partition", "column", "sofa", "machine"]:
		check(kinds.has(need_kind), "furniture_has_%s" % need_kind)
	check(decor_rug >= 4, "decor_rugs:%d" % decor_rug)
	check(decor_band >= 10, "decor_circulation_bands:%d" % decor_band)
	# 构型随种子变：两个种子的家具 kind 多重集签名不同
	var m77: Dictionary = gen.generate_versioned(77)
	var sig99 := ""
	var sig77 := ""
	for ob in m99.get("obstacles", []):
		sig99 += str((ob as Dictionary).get("kind", "")) + str((ob as Dictionary).get("room_id", ""))
	for ob in m77.get("obstacles", []):
		sig77 += str((ob as Dictionary).get("kind", "")) + str((ob as Dictionary).get("room_id", ""))
	check(sig99 != sig77, "furniture_varies_with_seed")
	print("PV4 SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("PV4 FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)
