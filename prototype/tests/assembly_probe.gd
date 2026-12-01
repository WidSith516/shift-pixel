extends SceneTree
## assembly_probe — 装配质量断言（对应 docs/body_assembly_plan.md 的 P1–P4）

const SHAPE = preload("res://body_shape.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("ASM PASS | ", label)
	else:
		failures.append(label)
		printerr("ASM FAIL | ", label)

func _av(over: Dictionary = {}) -> Dictionary:
	var a := {"id": "asm1", "sex": "neutral", "build": 1.0, "culture": "zh_mainland",
		"age_ratio": 0.30, "build_type": "slouched",
		"hair": {"id": "hair_crop"}, "hair_color": {"id": "c", "color": "3a2a1e"},
		"hair_highlight": "none",
		"clothing": {"id": "cloth_vest", "thickness": 0.03, "sleeves": false},
		"proportions": {"height_m": 1.72, "torso_h": 0.58, "leg_h": 0.62, "arm_h": 0.57,
			"leg_ratio": 0.38, "shoulder_mult": 1.0, "hip_mult": 1.0,
			"limb_mult": 1.0, "chest_mult": 1.0, "build": 1.0}}
	for k in over:
		a[str(k)] = over[k]
	return a

func _pal() -> Dictionary:
	return {"skin": Color(0.78, 0.65, 0.55), "hair": Color(0.4, 0.4, 0.4),
		"cloth": Color(0.3, 0.34, 0.3), "trouser": Color(0.25, 0.27, 0.28),
		"shoe": Color(0.12, 0.12, 0.13), "trim": Color(0.6, 0.5, 0.3)}

func _initialize() -> void:
	var parts: Array = SHAPE.build_person(_av(), {"build": 1.0, "sex": "neutral"}, _pal())

	# ── P1 斜方肌斜坡 ──
	var ramp: Array = []
	for p in parts:
		var d: Dictionary = p
		if str(d.get("slot", "")) == "trap_ramp":
			var c: Vector3 = d.get("center", Vector3.ZERO)
			var sz: Vector3 = d.get("size", Vector3.ZERO)
			ramp.append([c.y - sz.y * 0.5, sz.x * 0.5])
	check(ramp.size() >= 3, "trap_ramp_present:%d" % ramp.size())
	ramp.sort_custom(func(a, b): return float((a as Array)[0]) < float((b as Array)[0]))
	var mono := true
	var max_jump := 0.0
	for i in range(ramp.size() - 1):
		var lo_w := float((ramp[i] as Array)[1])
		var hi_w := float((ramp[i + 1] as Array)[1])
		if hi_w > lo_w + 0.001:
			mono = false
		max_jump = maxf(max_jump, absf(lo_w - hi_w))
	check(mono, "trap_ramp_narrows_upward")
	check(max_jump <= 0.050, "neck_shoulder_no_cliff:%.3f" % max_jump)
	# 斜坡必须真的接到颈根与肩之间
	var ramp_lo := float((ramp[0] as Array)[0])
	var ramp_hi := float((ramp[ramp.size() - 1] as Array)[0])
	check(ramp_lo <= SHAPE.SHOULDER_TOP + 0.006,
		"ramp_reaches_shoulder:%.3f" % ramp_lo)
	check(ramp_hi >= SHAPE.Y_NECK - 0.030, "ramp_reaches_neck:%.3f" % ramp_hi)

	# ── P2 手臂与躯干重叠 ──
	var torso_edge := 0.0
	for p in parts:
		var d2: Dictionary = p
		var sl := str(d2.get("slot", ""))
		if sl in ["torso", "shoulder_yoke"]:
			var c2: Vector3 = d2.get("center", Vector3.ZERO)
			var s2: Vector3 = d2.get("size", Vector3.ZERO)
			torso_edge = maxf(torso_edge, absf(c2.x) + s2.x * 0.5)
	var arm_inner := 9.0
	var arm_outer := 0.0
	for p in parts:
		var d3: Dictionary = p
		if str(d3.get("bone", "")) == "upperarm_r":
			var c3: Vector3 = d3.get("center", Vector3.ZERO)
			var s3: Vector3 = d3.get("size", Vector3.ZERO)
			arm_inner = minf(arm_inner, c3.x - s3.x * 0.5)
			arm_outer = maxf(arm_outer, c3.x + s3.x * 0.5)
	var overlap := torso_edge - arm_inner
	check(overlap >= 0.012, "arm_overlaps_torso:%.3f" % overlap)
	# 手臂必须够粗，正面才读得出来
	var arm_w := arm_outer - arm_inner
	check(arm_w >= 0.090, "arm_thick_enough:%.3f" % arm_w)

	# ── P3 袖子与垂布 ──
	for cfg in [
		{"id": "cloth_uniform", "sleeve_len": "long", "loose": 1.06, "tag": "long"},
		{"id": "cloth_scrubs", "sleeve_len": "short", "loose": 1.06, "tag": "short"},
	]:
		var av3: Dictionary = _av()
		av3["clothing"] = {"id": str(cfg.id), "thickness": 0.03, "sleeves": true,
			"sleeve_len": str(cfg.sleeve_len), "loose": float(cfg.loose)}
		var p3: Array = SHAPE.build_person(av3, {"build": 1.0, "sex": "neutral"}, _pal())
		var sleeve_n := 0
		var cuff_n := 0
		var sleeve_low := 9.0
		for q in p3:
			var d3: Dictionary = q
			var sl3 := str(d3.get("slot", ""))
			if sl3 == "sleeve":
				sleeve_n += 1
				var c3: Vector3 = d3.get("center", Vector3.ZERO)
				var s3: Vector3 = d3.get("size", Vector3.ZERO)
				sleeve_low = minf(sleeve_low, c3.y - s3.y * 0.5)
				# 袖子必须挂在手臂骨上，才能跟着动作摆动
				var b3 := str(d3.get("bone", ""))
				check(b3.begins_with("upperarm") or b3.begins_with("forearm"),
					"sleeve_on_arm_bone_%s:%s" % [str(cfg.tag), b3])
			elif sl3 == "cuff":
				cuff_n += 1
		check(sleeve_n >= 4, "sleeve_shell_%s:%d" % [str(cfg.tag), sleeve_n])
		check(cuff_n >= 2, "cuff_present_%s:%d" % [str(cfg.tag), cuff_n])
		if str(cfg.tag) == "long":
			check(sleeve_low < SHAPE.ELBOW_Y, "long_sleeve_past_elbow:%.3f" % sleeve_low)
		else:
			check(sleeve_low > SHAPE.ELBOW_Y + 0.10,
				"short_sleeve_above_elbow:%.3f" % sleeve_low)

	# 垂布：松量大的衣物下摆必须比躯干宽
	var av4: Dictionary = _av()
	av4["clothing"] = {"id": "cloth_loose", "thickness": 0.03, "sleeves": true,
		"sleeve_len": "long", "loose": 1.28}
	var p4: Array = SHAPE.build_person(av4, {"build": 1.0, "sex": "neutral"}, _pal())
	var hem_w := 0.0
	var torso_w := 0.0
	for q in p4:
		var d4: Dictionary = q
		var sl4 := str(d4.get("slot", ""))
		var c4: Vector3 = d4.get("center", Vector3.ZERO)
		var s4: Vector3 = d4.get("size", Vector3.ZERO)
		if sl4 == "hem":
			# 垂布是 6 片窄片，要测整圈外缘而不是单片宽度
			hem_w = maxf(hem_w, absf(c4.x) + s4.x * 0.5)
		elif sl4 == "torso":
			# 只取与下摆同高度的那层躯干来比，否则会拿肩宽当基准
			if c4.y - s4.y * 0.5 <= SHAPE.Y_HIP + 0.020 \
					and c4.y + s4.y * 0.5 >= SHAPE.Y_HIP - 0.020:
				torso_w = maxf(torso_w, s4.x)
	check(hem_w > 0.0, "drape_hem_present:%.3f" % hem_w)
	# hem_w 是半宽外缘，torso_w 是全宽 → 换算成同一口径再比
	var torso_half4: float = torso_w * 0.5
	check(hem_w > torso_half4 * 1.08,
		"drape_flares:%.3f>%.3f" % [hem_w, torso_half4 * 1.08])

	# 松量必须真的让袖子比手臂粗
	var av5: Dictionary = _av()
	av5["clothing"] = {"id": "cloth_loose", "thickness": 0.03, "sleeves": true,
		"sleeve_len": "long", "loose": 1.28}
	var p5: Array = SHAPE.build_person(av5, {"build": 1.0, "sex": "neutral"}, _pal())
	var sleeve_r := 0.0
	var arm_r := 0.0
	for q in p5:
		var d5: Dictionary = q
		var sl5 := str(d5.get("slot", ""))
		var s5: Vector3 = d5.get("size", Vector3.ZERO)
		if sl5 == "sleeve":
			sleeve_r = maxf(sleeve_r, s5.x * 0.5)
		elif sl5 == "arm":
			arm_r = maxf(arm_r, s5.x * 0.5)
	check(sleeve_r > arm_r + 0.010, "loose_sleeve_wider:%.3f>%.3f"
		% [sleeve_r, arm_r + 0.010])

	# ── 肘部：弯肘不穿模 ──
	var av6: Dictionary = _av()
	av6["clothing"] = {"id": "cloth_uniform", "thickness": 0.03, "sleeves": true,
		"sleeve_len": "long", "loose": 1.06}
	var p6: Array = SHAPE.build_person(av6, {"build": 1.0, "sex": "neutral"}, _pal())
	var elbow_n := 0
	var elbow_r := 0.0
	var up_r := 0.0
	var fore_r := 0.0
	for q in p6:
		var d6: Dictionary = q
		var sl6 := str(d6.get("slot", ""))
		var b6 := str(d6.get("bone", ""))
		var s6: Vector3 = d6.get("size", Vector3.ZERO)
		if sl6 == "elbow":
			elbow_n += 1
			elbow_r = maxf(elbow_r, s6.x * 0.5)
		elif sl6 == "sleeve":
			# 只取肘部附近的袖筒半径来比，肩部更粗会把基准抬高
			var cy6: Vector3 = d6.get("center", Vector3.ZERO)
			if absf(cy6.y - SHAPE.ELBOW_Y) <= 0.045:
				if b6.begins_with("upperarm"):
					up_r = maxf(up_r, s6.x * 0.5)
				elif b6.begins_with("forearm"):
					fore_r = maxf(fore_r, s6.x * 0.5)
	check(elbow_n >= 2, "elbow_ball_present:%d" % elbow_n)
	# 袖筒必须真的分成上下两段（分别挂在上臂与前臂骨上）
	check(up_r > 0.0 and fore_r > 0.0, "sleeve_split_at_elbow:%.3f/%.3f" % [up_r, fore_r])
	# 肘球要比袖筒粗，弯肘时才盖得住楔形缝
	check(elbow_r >= minf(up_r, fore_r) + 0.004,
		"elbow_ball_covers_bend:%.3f>=%.3f" % [elbow_r, minf(up_r, fore_r) + 0.004])

	# ── 垂布：两层、互相遮挡 ──
	var av7: Dictionary = _av()
	av7["clothing"] = {"id": "cloth_loose", "thickness": 0.03, "sleeves": true,
		"sleeve_len": "long", "loose": 1.28}
	var p7: Array = SHAPE.build_person(av7, {"build": 1.0, "sex": "neutral"}, _pal())
	var hem_n := 0
	var hem_bone_n := 0
	var bands := {}
	for q in p7:
		var d7: Dictionary = q
		if str(d7.get("slot", "")) != "hem":
			continue
		hem_n += 1
		if str(d7.get("bone", "")) == "hem":
			hem_bone_n += 1
		var c7: Vector3 = d7.get("center", Vector3.ZERO)
		var s7: Vector3 = d7.get("size", Vector3.ZERO)
		bands[snappedf(c7.y + s7.y * 0.5, 0.010)] = true
	check(hem_n >= 10, "drape_panels:%d" % hem_n)
	check(hem_bone_n >= 10, "hem_on_own_bone:%d" % hem_bone_n)
	check(bands.size() >= 2, "drape_two_layers:%d" % bands.size())

	# ── 头发：发缕级细节 ──
	var hair_parts: Array = SHAPE.build_person(_av({"hair": {"id": "hair_long_straight"}}),
		{"build": 1.0, "sex": "neutral"}, _pal())
	var fine := 0
	for q in hair_parts:
		var d8: Dictionary = q
		if not str(d8.get("slot", "")).begins_with("hair"):
			continue
		var s8: Vector3 = d8.get("size", Vector3.ZERO)
		if s8.x <= 0.020 and s8.y > 0.10:
			fine += 1
	check(fine >= 20, "hair_fine_strands:%d" % fine)

	# ── 头部特写三项：刘海不压眉 / 顶盖包住颅骨前缘 / 头发不是肤色 ──
	var brow_rel := 0.0
	var fringe_low := 9.0
	var cap_front := -9.0
	var skull_front := -9.0
	var skin_like := 0
	var skin_ref: Color = Color(0.78, 0.65, 0.55)
	var hair_ref: Color = Color(0.40, 0.40, 0.40)
	for p in SHAPE.build_person(_av({"hair": {"id": "hair_side_part_long"}}),
			{"build": 1.0, "sex": "neutral"}, _pal()):
		var d: Dictionary = p
		var sl := str(d.get("slot", ""))
		var c: Vector3 = d.get("center", Vector3.ZERO)
		var sz: Vector3 = d.get("size", Vector3.ZERO)
		var rel: float = c.y - SHAPE.Y_HEAD_BOTTOM
		if sl == "brow":
			brow_rel = maxf(brow_rel, rel)
		elif sl.begins_with("hair"):
			if c.z > 0.080 and rel > 0.150 and rel < 0.230:
				fringe_low = minf(fringe_low, rel - sz.y * 0.5)
			if rel > 0.200 and rel < 0.245:
				cap_front = maxf(cap_front, c.z + sz.z * 0.5)
			var col: Color = d.get("color", Color.BLACK)
			if col.v > hair_ref.v + 0.22 and absf(col.h - skin_ref.h) < 0.07 \
					and col.s < 0.35:
				skin_like += 1
		elif str(d.get("bone", "")) == "head" and rel > 0.200 and rel < 0.245:
			skull_front = maxf(skull_front, c.z + sz.z * 0.5)
	check(fringe_low >= brow_rel + 0.002,
		"fringe_above_brow:%.3f>=%.3f" % [fringe_low, brow_rel + 0.002])
	check(cap_front >= skull_front - 0.002,
		"cap_covers_skull_front:%.3f>=%.3f" % [cap_front, skull_front - 0.002])
	check(skin_like == 0, "hair_not_skin_coloured:%d" % skin_like)

	# ── P4 头顶发量 ──
	var head_top := 0.0
	var hair_top := 0.0
	for p in parts:
		var d4: Dictionary = p
		var c4: Vector3 = d4.get("center", Vector3.ZERO)
		var s4: Vector3 = d4.get("size", Vector3.ZERO)
		var sl4 := str(d4.get("slot", ""))
		if sl4 == "head" or sl4 == "jaw":
			head_top = maxf(head_top, c4.y + s4.y * 0.5)
		if sl4.begins_with("hair"):
			hair_top = maxf(hair_top, c4.y + s4.y * 0.5)
	check(hair_top - head_top >= 0.020,
		"hair_crown_volume:%.3f" % (hair_top - head_top))

	# ── P5 饱和度上限 ──
	var worst_s := 0.0
	var worst_id := ""
	for cid in ["cloth_vest", "cloth_uniform", "cloth_hi_vis", "cloth_tutu",
			"cloth_circus_stripe", "cloth_dress_floral"]:
		var oc: Dictionary = SHAPE.outfit_colors(cid)
		var col: Color = oc.get("cloth", Color.WHITE)
		var boosted: Color = SHAPE.boost_saturation(col)
		if boosted.s > worst_s:
			worst_s = boosted.s
			worst_id = cid
	check(worst_s <= 0.85, "cloth_saturation_capped:%s=%.2f" % [worst_id, worst_s])

	print("ASM SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("ASM FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)