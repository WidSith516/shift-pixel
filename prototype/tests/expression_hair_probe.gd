extends SceneTree
## expression_hair_probe — 表情多样性 + 头皮完整包裹 + 穹顶收弧 + 长发拼接。

const SHAPE = preload("res://body_shape.gd")
const HAIRGEN = preload("res://avatar_hair.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("EH PASS | ", label)
	else:
		failures.append(label)
		printerr("EH FAIL | ", label)

func _av(hid: String, over: Dictionary = {}) -> Dictionary:
	var a := {"id": "eh_" + hid, "sex": "neutral", "build": 1.0, "culture": "zh_mainland",
		"age_ratio": 0.30, "build_type": "slouched", "hair": {"id": hid},
		"hair_color": {"id": "c", "color": "2a2320"}, "hair_highlight": "none",
		"clothing": {"id": "cloth_scrubs", "thickness": 0.03, "sleeves": true},
		"proportions": {"height_m": 1.72, "torso_h": 0.58, "leg_h": 0.62, "arm_h": 0.57,
			"leg_ratio": 0.38, "shoulder_mult": 1.0, "hip_mult": 1.0,
			"limb_mult": 1.0, "chest_mult": 1.0, "build": 1.0}}
	for k in over:
		a[str(k)] = over[k]
	return a

func _pal() -> Dictionary:
	return {"skin": Color(0.78, 0.65, 0.55), "hair": Color(0.14, 0.12, 0.11),
		"cloth": Color(0.3, 0.34, 0.3), "trouser": Color(0.25, 0.27, 0.28),
		"shoe": Color(0.12, 0.12, 0.13), "trim": Color(0.5, 0.55, 0.5)}

func _initialize() -> void:
	# ① 表情多样性：不能人人都在笑
	var seen := {}
	var smile := 0
	for i in range(160):
		var e := SHAPE.expression_for(_av("hair_crop", {"id": "ex_%d" % i}))
		seen[str(e.id)] = int(seen.get(str(e.id), 0)) + 1
		if str(e.id) == "gentle":
			smile += 1
	check(seen.size() >= 5, "expression_variety:%d" % seen.size())
	check(float(smile) / 160.0 <= 0.28, "smile_is_minority:%.2f" % (float(smile) / 160.0))
	var calm := int(seen.get("neutral", 0)) + int(seen.get("serious", 0)) + int(seen.get("tired", 0))
	check(calm >= 80, "calm_dominant:%d/160" % calm)

	# ② 表情真的改变嘴角：gentle 高于 sad
	var mg := _mouth_y(_av("hair_crop", {"expression": "gentle"}))
	var ms := _mouth_y(_av("hair_crop", {"expression": "sad"}))
	check(mg > ms + 0.002, "mouth_corner_differs:%.4f>%.4f" % [mg, ms])
	# 表情真的改变眉毛：stern 内端低于 sad
	var bg := _brow_inner_y(_av("hair_crop", {"expression": "stern"}))
	var bs := _brow_inner_y(_av("hair_crop", {"expression": "sad"}))
	check(bs > bg + 0.001, "brow_inner_differs:%.4f>%.4f" % [bs, bg])

	# ③ 头皮完整包裹：在颅顶整圈与耳高侧后半圈上，
	# 头发在该方向的外缘必须达到同一高度上**真实颅骨**的外缘。
	var wrap_bad: Array = []
	for hid in ["hair_crop", "hair_long_straight", "hair_floor", "hair_bun", "hair_curly"]:
		var parts: Array = SHAPE.build_person(_av(hid), {}, _pal())
		var zo: float = _skull_z(parts)
		var miss := 0
		var detail := ""
		for a in range(0, 360, 30):
			var rad := deg_to_rad(float(a))
			if not _cover_ok(parts, 0.200, 0.216, rad, zo):
				miss += 1
				detail += "crown%d " % a
			if absf(float(a)) > 55.0 and absf(float(a)) < 305.0:
				if not _cover_ok(parts, 0.132, 0.148, rad, zo):
					miss += 1
					detail += "ear%d " % a
		if miss > 0:
			print("   MISS ", hid, " ", detail)
			wrap_bad.append("%s:%d" % [hid, miss])
	check(wrap_bad.is_empty(), "scalp_fully_wrapped:%s" % str(wrap_bad))

	# ④ 穹顶：按顶盖自身的三个高度层测轮廓宽度，必须随高度收窄（不是方盒）
	var cap_parts: Array = SHAPE.build_person(_av("hair_crop"), {}, _pal())
	var hy_lo := 1.0e9
	var hy_hi := -1.0e9
	for p in cap_parts:
		var d: Dictionary = p
		if not str(d.get("slot", "")).begins_with("hair"):
			continue
		var c: Vector3 = d.get("center", Vector3.ZERO)
		var sz: Vector3 = d.get("size", Vector3.ZERO)
		# 只看顶盖范围（排除后发与刘海）
		if c.z > 0.060 or c.y - sz.y * 0.5 < SHAPE.Y_HEAD_TOP - 0.030:
			continue
		hy_lo = minf(hy_lo, c.y - sz.y * 0.5)
		hy_hi = maxf(hy_hi, c.y + sz.y * 0.5)
	var widths: Array = []
	if hy_hi > hy_lo:
		for f in [0.15, 0.50, 0.85]:
			var lvl: float = hy_lo + (hy_hi - hy_lo) * float(f)
			var wmax := 0.0
			for p in cap_parts:
				var d2: Dictionary = p
				if not str(d2.get("slot", "")).begins_with("hair"):
					continue
				var c2: Vector3 = d2.get("center", Vector3.ZERO)
				var s2: Vector3 = d2.get("size", Vector3.ZERO)
				if c2.y + s2.y * 0.5 < lvl or c2.y - s2.y * 0.5 > lvl:
					continue
				wmax = maxf(wmax, absf(c2.x) + s2.x * 0.5)
			widths.append(wmax)
	check(widths.size() == 3, "dome_levels:%d" % widths.size())
	if widths.size() == 3:
		var w_lo := float(widths[0])
		var w_hi := float(widths[2])
		check(w_hi < w_lo * 0.90,
			"dome_tapers:%.3f<%.3f" % [w_hi, w_lo * 0.90])

	# ⑤ 长发拼接：束数够多，且发梢长度不齐
	var long_parts: Array = SHAPE.build_person(_av("hair_long_straight"), {}, _pal())
	var strands := 0
	var bottoms := {}
	for p in long_parts:
		var d2: Dictionary = p
		if not str(d2.get("slot", "")).begins_with("hair"):
			continue
		var c2: Vector3 = d2.get("center", Vector3.ZERO)
		var s2: Vector3 = d2.get("size", Vector3.ZERO)
		if s2.y > 0.10 and s2.z < 0.055:
			strands += 1
			bottoms[snappedf(c2.y - s2.y * 0.5, 0.004)] = true
	check(strands >= 20, "long_strands:%d" % strands)
	check(bottoms.size() >= 5, "strand_lengths_vary:%d" % bottoms.size())

	print("EH SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("EH FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)

## 在给定高度带、给定方位上，是否存在伸到颅骨外侧的头发。
## 颅骨按椭圆近似：半宽 0.088、半深 0.098。
func _skull_z(parts: Array) -> float:
	# 取头骨 z 范围的中点（而不是各部件中心的平均：新的脸型方块会把平均带偏）
	var lo := 1.0e9
	var hi := -1.0e9
	for p in parts:
		var d: Dictionary = p
		if str(d.get("bone", "")) != "head":
			continue
		if str(d.get("slot", "")).begins_with("hair"):
			continue
		var c: Vector3 = d.get("center", Vector3.ZERO)
		var sz: Vector3 = d.get("size", Vector3.ZERO)
		lo = minf(lo, c.z - sz.z * 0.5)
		hi = maxf(hi, c.z + sz.z * 0.5)
	return (lo + hi) * 0.5 if hi > lo else 0.0


## 某高度带内，指定方向上「某类部件」能达到的最大外缘（相对 z_off）
func _reach(parts: Array, y_lo: float, y_hi: float, rad: float, z_off: float,
		hair: bool) -> float:
	var dir := Vector2(sin(rad), cos(rad))
	var lo: float = SHAPE.Y_HEAD_BOTTOM + y_lo
	var hi: float = SHAPE.Y_HEAD_BOTTOM + y_hi
	var best := -9.0
	for p in parts:
		var d: Dictionary = p
		var is_hair := str(d.get("slot", "")).begins_with("hair")
		if is_hair != hair:
			continue
		if not is_hair and str(d.get("bone", "")) != "head":
			continue
		var c: Vector3 = d.get("center", Vector3.ZERO)
		var sz: Vector3 = d.get("size", Vector3.ZERO)
		if c.y + sz.y * 0.5 < lo or c.y - sz.y * 0.5 > hi:
			continue
		for sx in [-1.0, 1.0]:
			for sz2 in [-1.0, 1.0]:
				var px: float = c.x + float(sx) * sz.x * 0.5
				var pz: float = c.z + float(sz2) * sz.z * 0.5
				best = maxf(best, px * dir.x + (pz - z_off) * dir.y)
	return best


## 该方向头发外缘必须达到颅骨外缘（容差 2mm）
func _cover_ok(parts: Array, y_lo: float, y_hi: float, rad: float, z_off: float) -> bool:
	var skull := _reach(parts, y_lo, y_hi, rad, z_off, false)
	var hair := _reach(parts, y_lo, y_hi, rad, z_off, true)
	if skull <= -8.0:
		return true          # 该高度没有颅骨部件（例如已在颈下），不要求
	if hair <= -8.0:
		return false
	return hair >= skull - 0.002


## 嘴角平均高度（左/右两侧小段）
func _mouth_y(av: Dictionary) -> float:
	var total := 0.0
	var n := 0
	for p in SHAPE.build_person(av, {}, _pal()):
		var d: Dictionary = p
		# 嘴角：取上唇最外侧的两段（|x| 最大）
		if str(d.get("slot", "")) == "mouth_upper":
			var c3: Vector3 = d.get("center", Vector3.ZERO)
			if absf(c3.x) > 0.010:
				total += c3.y
				n += 1
	return total / float(n) if n > 0 else 0.0

## 眉毛内端（|x| 最小的一侧最低 y）
func _brow_inner_y(av: Dictionary) -> float:
	var best := 9.0
	for p in SHAPE.build_person(av, {}, _pal()):
		var d: Dictionary = p
		if str(d.get("slot", "")) != "brow":
			continue
		var c: Vector3 = d.get("center", Vector3.ZERO)
		if c.x < 0.0:
			best = minf(best, c.y) if best < 9.0 else c.y
	return best