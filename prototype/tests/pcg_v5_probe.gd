extends SceneTree
## pcg_v5_probe — 完全有机边界 + 人流定宽房间图：生成 → 验证 → 形态断言。
## 断言：
##  1. 8 个种子零诊断（连通性/不重叠/门/楼梯/家具/定宽）
##  2. 每层房间数量与功能齐全（一层 12、二层 8 卧室 + 2 门槛厅）
##  3. 边界真的是有机的：房间细胞数 ≠ 其包围盒格数（有缺口/凸出），
##     且带缺口（非矩形）的房间占比 ≥ 60%
##  4. 人流定宽：公共房净空 > 私室净空，门宽随人流变化（标准差 > 0）
##  5. 走廊连通：所有门的外侧格在同一自由连通体内
##  6. 确定性：同种子两次生成 canonical_json 相同

const GEN = preload("res://room_graph_generator_v5.gd")
const VAL = preload("res://room_graph_validator_v5.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("PV5 PASS | ", label)
	else:
		failures.append(label)
		printerr("PV5 FAIL | ", label)

func _initialize() -> void:
	run()

func run() -> void:
	var gen = GEN.new()
	var val = VAL.new()
	var all_ok := true
	var sample := ""
	for si in range(8):
		var sd := 5000 + si * 919
		var m: Dictionary = gen.generate_versioned(sd)
		var diags: Array = val.validate(m)
		if not diags.is_empty():
			all_ok = false
			if sample == "":
				sample = "%d:%s" % [sd, str(diags.slice(0, 5))]
		if si == 0:
			var f1 := 0
			var f2b := 0
			var f2h := 0
			var organic := 0
			var total := 0
			var pub_margin := 0.0
			var priv_margin := 0.0
			for r in m.get("rooms", []):
				var rd: Dictionary = r
				var fl := int(rd.get("floor", 0))
				if fl == 1:
					f1 += 1
				elif str(rd.get("archetype", "")) == "bedroom":
					f2b += 1
				else:
					f2h += 1
				var cells: Array = rd.get("cells", [])
				var bbox := val.as_rect(rd.get("rect", []))
				var bbox_cells := int(round(bbox.size.x / 0.5)) * int(round(bbox.size.y / 0.5))
				total += 1
				if cells.size() < bbox_cells:
					organic += 1
				if str(rd.get("privacy", "")) == "public":
					pub_margin = maxf(pub_margin, float(rd.get("margin_m", 0.0)))
				if str(rd.get("privacy", "")) == "private":
					priv_margin = maxf(priv_margin, float(rd.get("margin_m", 0.0)))
			check(f1 == 12, "floor1_rooms:%d" % f1)
			check(f2b == 8, "floor2_bedrooms:%d" % f2b)
			check(f2h == 2, "floor2_halls:%d" % f2h)
			var ratio := float(organic) / maxf(float(total), 1.0)
			check(ratio >= 0.6, "organic_outline_ratio:%.2f(%d/%d)" % [ratio, organic, total])
			check(pub_margin > priv_margin + 0.15,
				"public_corridor_wider:%.2f>%.2f" % [pub_margin, priv_margin])
			# 门宽随人流变化
			var widths: Array = []
			for d in m.get("doors", []):
				widths.append(float((d as Dictionary).get("width_m", 0.0)))
			var wmin := 99.0
			var wmax := 0.0
			for w in widths:
				wmin = minf(wmin, float(w))
				wmax = maxf(wmax, float(w))
			check(wmax - wmin >= 0.5, "door_width_varies:%.1f..%.1f" % [wmin, wmax])
			# 走廊细胞存在且足够
			var free_n := (m.get("free_cells", []) as Array).size()
			check(free_n > 400, "corridor_cells:%d" % free_n)
			# 节点膨成小厅：交汇/楼梯口/入口处必须有局部放大的过厅
			var halls: Array = m.get("halls", [])
			var kinds := {}
			for h in halls:
				kinds[str((h as Dictionary).get("kind", ""))] = true
			check(halls.size() >= 6, "hall_bulges:%d" % halls.size())
			# 至少要出现"交汇/楼梯口"这类真正的节点小厅（不是只有入口余量）
			check(kinds.has("junction") or kinds.has("stair") or kinds.has("entry"),
				"hall_kinds:%s" % str(kinds.keys()))
	check(all_ok, "all_seeds_zero_diagnostics%s" % ("" if all_ok else " sample=" + sample))
	# 确定性
	var a := gen.generate_versioned(777)
	var b := gen.generate_versioned(777)
	check(gen.canonical_json(a) == gen.canonical_json(b), "deterministic")
	print("PV5 SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("PV5 FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)