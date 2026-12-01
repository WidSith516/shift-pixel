extends SceneTree
## hair_coverage_probe — 头发必须真正包住头，不能只有一顶薄帽。
## 断言：非秃发型都要覆盖到鬓角高度、达到太阳穴宽度、并前出发际线。

const SHAPE = preload("res://body_shape.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("HC PASS | ", label)
	else:
		failures.append(label)
		printerr("HC FAIL | ", label)

func _av(hair_id: String) -> Dictionary:
	return {"id": "hc_" + hair_id, "sex": "neutral", "build": 1.0, "culture": "zh_mainland",
		"age_ratio": 0.30, "hair": {"id": hair_id},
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
	# 覆盖所有非秃、非头帽发型
	var pj = JSON.parse_string(FileAccess.get_file_as_string("res://data/avatar/parts.json"))
	var hairs: Array = (pj.get("hair", []) as Array) if pj is Dictionary else []
	check(hairs.size() >= 25, "hair_count:%d" % hairs.size())
	var bad: Array = []
	var measured := 0
	for h in hairs:
		var hid := str((h as Dictionary).get("id", ""))
		if hid == "" or SHAPE.HAIR_BALD.has(hid) or SHAPE.HAIR_HEADWEAR.has(hid):
			continue
		# 铲青款（两侧剃光）按设计不该有鬓角覆盖，另用规则检查
		var st: Dictionary = SHAPE.HAIRGEN.PRESETS.get(hid, {})
		var side_cfg: Dictionary = SHAPE.HAIRGEN.SIDE_TYPES.get(
			str(st.get("side", "s_short")), {})
		if bool(side_cfg.get("none", false)):
			var pn: Array = SHAPE.build_person(_av(hid), {}, _pal())
			var crown := 0
			var crown_top := -9.0
			for p in pn:
				var dn: Dictionary = p
				if not str(dn.get("slot", "")).begins_with("hair"):
					continue
				var cn: Vector3 = dn.get("center", Vector3.ZERO)
				var sn: Vector3 = dn.get("size", Vector3.ZERO)
				# 只统计顶盖/后脑（不在颞部）
				if absf(cn.x) < 0.070 or cn.z < -0.040:
					crown += 1
					crown_top = maxf(crown_top, cn.y + sn.y * 0.5)
			check(crown >= 4, "undercut_covers_crown:%s=%d" % [hid, crown])
			check(crown_top > SHAPE.Y_HEAD_BOTTOM + 0.220,
				"undercut_reaches_top:%s=%.3f" % [hid, crown_top - SHAPE.Y_HEAD_BOTTOM])
			continue
		var parts: Array = SHAPE.build_person(_av(hid), {}, _pal())
		var low := 9.0
		var wide := 0.0
		var front := -9.0
		var n := 0
		for p in parts:
			var d: Dictionary = p
			if not str(d.get("slot", "")).begins_with("hair"):
				continue
			n += 1
			var c: Vector3 = d.get("center", Vector3.ZERO)
			var s: Vector3 = d.get("size", Vector3.ZERO)
			low = minf(low, c.y - s.y * 0.5)
			wide = maxf(wide, absf(c.x) + s.x * 0.5)
			front = maxf(front, c.z + s.z * 0.5)
		measured += 1
		# 必须盖到耳上（鬓角）、宽过太阳穴、前出发际线
		if n < 6 or low > SHAPE.Y_HEAD_BOTTOM + 0.115 or wide < 0.098 or front < 0.090:
			bad.append("%s(n=%d,low=%.3f,wide=%.3f,front=%.3f)"
				% [hid, n, low - SHAPE.Y_HEAD_BOTTOM, wide, front])
	check(measured > 0, "styles_measured:%d" % measured)
	check(bad.is_empty(), "hair_covers_head:%s" % str(bad).left(300))

	# 秃头必须真的是秃的（不能也被加上外壳）
	var shaved: Array = SHAPE.build_person(_av("hair_shaved"), {}, _pal())
	var shaved_n := 0
	var shaved_low := 9.0
	for p in shaved:
		var d2: Dictionary = p
		if str(d2.get("slot", "")).begins_with("hair"):
			shaved_n += 1
			var c2: Vector3 = d2.get("center", Vector3.ZERO)
			var s2: Vector3 = d2.get("size", Vector3.ZERO)
			shaved_low = minf(shaved_low, c2.y - s2.y * 0.5)
	check(shaved_n <= 3, "shaved_stays_bald:%d" % shaved_n)
	check(shaved_low > SHAPE.Y_HEAD_BOTTOM + 0.150, "shaved_no_side_coverage:%.3f"
		% (shaved_low - SHAPE.Y_HEAD_BOTTOM))

	# 短发（寸头）外壳更薄，但不能缺覆盖
	var buzz: Array = SHAPE.build_person(_av("hair_buzz_grey"), {}, _pal())
	var buzz_low := 9.0
	var buzz_top := -9.0
	for p in buzz:
		var d3: Dictionary = p
		if str(d3.get("slot", "")).begins_with("hair"):
			var c3: Vector3 = d3.get("center", Vector3.ZERO)
			var s3: Vector3 = d3.get("size", Vector3.ZERO)
			buzz_low = minf(buzz_low, c3.y - s3.y * 0.5)
			buzz_top = maxf(buzz_top, c3.y + s3.y * 0.5)
	check(buzz_low < SHAPE.Y_HEAD_BOTTOM + 0.115, "buzz_covers_sides:%.3f"
		% (buzz_low - SHAPE.Y_HEAD_BOTTOM))

	print("HC SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("HC FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)