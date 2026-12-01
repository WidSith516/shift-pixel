extends SceneTree
## hair_design_probe — 新头发管线的设计约束：
##  ① 刘海绝不遮眼
##  ② 分缝款必须切开顶盖并留缝底
##  ③ 发量密度：每档的部件数量必须达到下限
##  ④ 长度档必须真的够长（发梢下探到位）
##  ⑤ 后发多层（layers>=2 的档位在后脑要有 ≥2 层）
##  ⑥ 斜放发片存在（波浪/脏辫/辫子）
##  ⑦ 眉毛必须是多段弧线，且眉峰高于眉尾

const SHAPE = preload("res://body_shape.gd")
const HAIRGEN = preload("res://avatar_hair.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("HD PASS | ", label)
	else:
		failures.append(label)
		printerr("HD FAIL | ", label)

func _av(hid: String) -> Dictionary:
	return {"id": "hd_" + hid, "sex": "neutral", "build": 1.0, "culture": "zh_mainland",
		"age_ratio": 0.30, "build_type": "slouched", "hair": {"id": hid},
		"hair_color": {"id": "c", "color": "2a2320"}, "hair_highlight": "none",
		"clothing": {"id": "cloth_scrubs", "thickness": 0.03, "sleeves": true},
		"proportions": {"height_m": 1.72, "torso_h": 0.58, "leg_h": 0.62, "arm_h": 0.57,
			"leg_ratio": 0.38, "shoulder_mult": 1.0, "hip_mult": 1.0,
			"limb_mult": 1.0, "chest_mult": 1.0, "build": 1.0}}

func _pal() -> Dictionary:
	return {"skin": Color(0.78, 0.65, 0.55), "hair": Color(0.14, 0.12, 0.11),
		"cloth": Color(0.3, 0.34, 0.3), "trouser": Color(0.25, 0.27, 0.28),
		"shoe": Color(0.12, 0.12, 0.13), "trim": Color(0.5, 0.55, 0.5)}

func _initialize() -> void:
	var pj = JSON.parse_string(FileAccess.get_file_as_string("res://data/avatar/parts.json"))
	var hairs: Array = (pj.get("hair", []) as Array) if pj is Dictionary else []
	check(hairs.size() >= 30, "hair_count:%d" % hairs.size())

	# ① 刘海不遮眼
	var blockers: Array = []
	for h in hairs:
		var hid := str((h as Dictionary).get("id", ""))
		if hid == "" or HAIRGEN.is_headwear(hid):
			continue
		for p in SHAPE.build_person(_av(hid), {}, _pal()):
			var d: Dictionary = p
			if not str(d.get("slot", "")).begins_with("hair"):
				continue
			var c: Vector3 = d.get("center", Vector3.ZERO)
			var sz: Vector3 = d.get("size", Vector3.ZERO)
			var ry: float = c.y - SHAPE.Y_HEAD_BOTTOM
			if c.z + sz.z * 0.5 >= 0.075 and ry + sz.y * 0.5 > 0.118 \
					and ry - sz.y * 0.5 < 0.152 and absf(c.x) - sz.x * 0.5 < 0.065:
				blockers.append(hid)
				break
	check(blockers.is_empty(), "fringe_never_covers_eyes:%s" % str(blockers).left(200))

	# ② 分缝
	for hid2 in ["hair_part", "hair_side_part_long", "hair_long_straight"]:
		var cap_n := 0
		var seam := false
		for p in SHAPE.build_person(_av(hid2), {}, _pal()):
			var d2: Dictionary = p
			if not str(d2.get("slot", "")).begins_with("hair"):
				continue
			var c2: Vector3 = d2.get("center", Vector3.ZERO)
			var s2: Vector3 = d2.get("size", Vector3.ZERO)
			var ry2: float = c2.y - SHAPE.Y_HEAD_BOTTOM
			if ry2 > 0.20 and s2.x < 0.198:
				cap_n += 1
			if s2.x < 0.020 and ry2 > 0.19 and s2.z < 0.14:
				seam = true
		check(cap_n >= 3, "parting_splits_cap:%s=%d" % [hid2, cap_n])
		check(seam, "parting_has_seam:" + hid2)

	# ③ 密度下限（按档位）
	var density := {"super_short": 8, "short": 14, "medium": 20, "shoulder": 30,
		"chest": 34, "waist": 36, "hip": 32, "floor": 30}
	for tn in density:
		var n := 0
		var sample := ""
		for h3 in hairs:
			var hid3 := str((h3 as Dictionary).get("id", ""))
			var st3: Dictionary = HAIRGEN.PRESETS.get(hid3, {})
			var bk3: Dictionary = HAIRGEN.BACK_TYPES.get(
				str(st3.get("back", "b_short")), {})
			if str(bk3.get("tier", "")) == str(tn) and not bool(st3.get("bald", false)):
				sample = hid3
				break
		if sample == "":
			continue
		for p in SHAPE.build_person(_av(sample), {}, _pal()):
			if str((p as Dictionary).get("slot", "")).begins_with("hair"):
				n += 1
		check(n >= int(density[tn]), "density_%s:%s=%d>=%d" % [tn, sample, n, int(density[tn])])

	# ④ 长度：实际发梢必须落在该档声明深度的 3cm 容差内
	for tn2 in HAIRGEN.TIERS:
		var td: Dictionary = HAIRGEN.TIERS[tn2]
		var samp := ""
		for h4 in hairs:
			var hid4 := str((h4 as Dictionary).get("id", ""))
			var st4: Dictionary = HAIRGEN.PRESETS.get(hid4, {})
			var bk4: Dictionary = HAIRGEN.BACK_TYPES.get(
				str(st4.get("back", "b_short")), {})
			if str(bk4.get("tier", "")) == str(tn2) and not bool(st4.get("bald", false)):
				samp = hid4
				break
		if samp == "":
			continue
		var low := 9.0
		for p in SHAPE.build_person(_av(samp), {}, _pal()):
			var d4: Dictionary = p
			if not str(d4.get("slot", "")).begins_with("hair"):
				continue
			var c4: Vector3 = d4.get("center", Vector3.ZERO)
			var s4: Vector3 = d4.get("size", Vector3.ZERO)
			low = minf(low, c4.y - s4.y * 0.5 - SHAPE.Y_HEAD_BOTTOM)
		var declared: float = float(td.get("bottom", 0.0))
		check(low <= declared + 0.030,
			"length_%s:%.3f<=%.3f" % [tn2, low, declared + 0.030])

	# ④b 头发全片的链接节点必须是 head 骨（用户要求钉死挂点）
	var bad_bone: Array = []
	for h5 in hairs:
		var hid5 := str((h5 as Dictionary).get("id", ""))
		# 头帽是历史资产，披肩本来就要挂在 chest 上，属于设计内
		if HAIRGEN.is_headwear(hid5):
			continue
		for p in SHAPE.build_person(_av(hid5), {}, _pal()):
			var d5: Dictionary = p
			if str(d5.get("slot", "")).begins_with("hair") \
					and str(d5.get("bone", "")) != "head":
				bad_bone.append(hid5)
				break
	check(bad_bone.is_empty(), "hair_bone_is_head:%s" % str(bad_bone).left(160))

	# ⑤ 后发多层
	for hid5b in ["hair_long_straight", "hair_part", "hair_floor"]:
		var back_n := 0
		for p in SHAPE.build_person(_av(hid5b), {}, _pal()):
			var d5: Dictionary = p
			if str(d5.get("slot", "")).begins_with("hair") \
					and (d5.get("center", Vector3.ZERO) as Vector3).z < -0.080:
				back_n += 1
		check(back_n >= 2, "back_layered:%s=%d" % [hid5b, back_n])

	# ⑥ 斜放发片
	var angled := 0
	for hid6 in ["hair_long_wavy", "hair_dreads", "hair_twin_braids", "hair_braid"]:
		for p in SHAPE.build_person(_av(hid6), {}, _pal()):
			var d6: Dictionary = p
			if str(d6.get("slot", "")).begins_with("hair") \
					and (d6.get("rot", Vector3.ZERO) as Vector3) != Vector3.ZERO:
				angled += 1
	check(angled >= 8, "angled_strands:%d" % angled)

	# ⑦ 眉毛：多段弧线，眉峰高于眉尾
	var brows: Array = []
	for p in SHAPE.build_person(_av("hair_crop"), {}, _pal()):
		var d7: Dictionary = p
		if str(d7.get("slot", "")) == "brow":
			var c7: Vector3 = d7.get("center", Vector3.ZERO)
			brows.append([c7.x, c7.y])
	check(brows.size() >= 8, "brow_arc_segments:%d" % brows.size())
	var left: Array = []
	for b in brows:
		if float((b as Array)[0]) < 0.0:
			left.append(b)
	left.sort_custom(func(x, y): return float((x as Array)[0]) < float((y as Array)[0]))
	if left.size() >= 3:
		var inner_y := float((left[0] as Array)[1])
		var peak_y := -9.0
		for b in left:
			peak_y = maxf(peak_y, float((b as Array)[1]))
		check(peak_y > inner_y + 0.002, "brow_has_arch:%.4f>%.4f" % [peak_y, inner_y])
	else:
		check(false, "brow_arc_left_missing")

	print("HD SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("HD FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)
