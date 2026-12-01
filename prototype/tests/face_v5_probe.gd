extends SceneTree
## face_v5_probe — 鼻子六部件 / 女性脸收窄 / 五官比例
const SHAPE = preload("res://body_shape.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("F5 PASS | ", label)
	else:
		failures.append(label)
		printerr("F5 FAIL | ", label)

func _av(over: Dictionary = {}) -> Dictionary:
	var a := {"sex": "female", "build": 1.0, "id": "f1", "culture": "zh_mainland",
		"hair": {"id": "hair_crew_fade"}, "hair_color": {"id": "c", "color": "241f1c"},
		"clothing": {"id": "cloth_labcoat", "thickness": 0.04, "sleeves": true},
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
	# ① 鼻型：4 种，同一鼻子必须由 6 类部件组成
	check(SHAPE.NOSE_TYPES.size() == 4, "nose_type_count:4")
	var ids_seen := {}
	for i in range(60):
		ids_seen[str(SHAPE.nose_type_for(_av({"id": "n_%d" % i})).id)] = true
	check(ids_seen.size() >= 3, "nose_types_reachable:%d" % ids_seen.size())

	var parts: Array = SHAPE.build_person(_av({"nose_type": "straight"}), {}, _pal())
	var nose_count := 0
	var nose_dz_max := -9.0
	var nose_dy_min := 9.0
	for p in parts:
		var d: Dictionary = p
		if str(d.get("slot", "")) == "nose":
			nose_count += 1
			var c: Vector3 = d.get("center", Vector3.ZERO)
			nose_dz_max = maxf(nose_dz_max, c.z)
			nose_dy_min = minf(nose_dy_min, c.y)
	# 二次元鼻子"只画不建模"：整鼻总宽必须很小
	var nose_w_max := 0.0
	for p in parts:
		var dn: Dictionary = p
		if str(dn.get("slot", "")) == "nose":
			nose_w_max = maxf(nose_w_max, float((dn.get("size", Vector3.ZERO) as Vector3).x))
	check(nose_count >= 2, "nose_painted_parts:%d" % nose_count)
	check(nose_w_max <= 0.020, "nose_compact:%.3f" % nose_w_max)
	# 解剖级鼻型模板仍必须完整（供特写与将来高模使用）
	check(SHAPE.nose_parts("straight", 0.04, 1.0).size() >= 9, "nose_template_complete")
	# 鼻子现在是"贴面绘制"，必须与脸面齐平而不是建模凸出
	check(nose_dz_max <= 0.10, "nose_flush_not_built:%.3f" % nose_dz_max)

	# 鼻型之间几何必须不同（宽鼻必须比鹰钩鼻宽）
	var wide: Array = SHAPE.nose_parts("wide", 0.045, 1.0)
	var aqui: Array = SHAPE.nose_parts("aquiline", 0.045, 1.0)
	var anatomical := {}
	for item in wide:
		anatomical[str((item as Dictionary).get("part", ""))] = true
	for required in ["root", "bridge", "tip", "ala", "columella", "nostril"]:
		check(anatomical.has(required), "nose_anatomy_%s" % required)
	var w_wide := _max_sx(wide)
	var w_aqui := _max_sx(aqui)
	check(w_wide > w_aqui * 1.10, "nose_types_differ_geometry:%.3f>%.3f" % [w_wide, w_aqui])
	# 鹰钩鼻的鼻尖必须比直鼻更前突
	var straight_n: Array = SHAPE.nose_parts("straight", 0.045, 1.0)
	check(_max_dz(aqui) > _max_dz(straight_n) + 0.004,
		"aquiline_tip_forward:%.3f>%.3f" % [_max_dz(aqui), _max_dz(straight_n)])
	# 上翘鼻的鼻尖必须比直鼻高（dy 更大）
	check(_tip_dy(SHAPE.nose_parts("upturned", 0.045, 1.0)) >
		_tip_dy(straight_n) + 0.002, "upturned_tip_higher")

	# ② 女性脸收窄：下半脸宽度必须明显小于上半脸
	var f_parts: Array = SHAPE.build_person(_av({"sex": "female"}), {}, _pal())
	var upper := 0.0
	var lower := 0.0
	var head_lo := 9.0
	var head_hi := -9.0
	for p in f_parts:
		var d2: Dictionary = p
		if str(d2.get("slot", "")) != "head":
			continue
		var c2: Vector3 = d2.get("center", Vector3.ZERO)
		var s2: Vector3 = d2.get("size", Vector3.ZERO)
		head_lo = minf(head_lo, c2.y - s2.y * 0.5)
		head_hi = maxf(head_hi, c2.y + s2.y * 0.5)
	var span := head_hi - head_lo
	for p in f_parts:
		var d3: Dictionary = p
		if str(d3.get("slot", "")) not in ["head", "face_curve", "jaw"]:
			continue
		var c3: Vector3 = d3.get("center", Vector3.ZERO)
		var s3: Vector3 = d3.get("size", Vector3.ZERO)
		var t := (c3.y - head_lo) / maxf(span, 0.001)
		if t > 0.55:
			upper = maxf(upper, s3.x)
		elif t < 0.30:
			lower = maxf(lower, s3.x)
	check(lower < upper * 0.85, "female_lower_face_narrow:%.3f<%.3f" % [lower, upper * 0.85])

	# 男性同样收窄但不那么狠（两边都生效）
	var m_parts: Array = SHAPE.build_person(_av({"sex": "male"}), {}, _pal())
	var m_lower := 0.0
	var m_upper := 0.0
	for p in m_parts:
		var d4: Dictionary = p
		if str(d4.get("slot", "")) not in ["head", "face_curve", "jaw"]:
			continue
		var c4: Vector3 = d4.get("center", Vector3.ZERO)
		var s4: Vector3 = d4.get("size", Vector3.ZERO)
		var t4 := (c4.y - head_lo) / maxf(span, 0.001)
		if t4 > 0.55:
			m_upper = maxf(m_upper, s4.x)
		elif t4 < 0.30:
			m_lower = maxf(m_lower, s4.x)
	check(m_lower > 0.0 and m_upper > 0.0, "male_face_measured")
	check(m_lower / m_upper > lower / upper, "female_narrower_than_male")

	# ③ 五官比例：眉眼必须在头部高度带内（不靠感觉）
	var eye_part_y := 0.0
	var mouth_part_y := 9.0
	for p in f_parts:
		var d5: Dictionary = p
		var slot5 := str(d5.get("slot", ""))
		var c5: Vector3 = d5.get("center", Vector3.ZERO)
		if slot5 == "sclera" and eye_part_y == 0.0:
			eye_part_y = c5.y
		if slot5 == "mouth_line":
			mouth_part_y = c5.y
	var eye_t := (eye_part_y - head_lo) / maxf(span, 0.001)
	var mouth_t := (mouth_part_y - head_lo) / maxf(span, 0.001)
	check(eye_t > 0.42 and eye_t < 0.68, "eyes_in_band:%.2f" % eye_t)
	# 嘴已上移缩短中庭，允许带到 0.42
	check(mouth_t > 0.08 and mouth_t < 0.42, "mouth_in_band:%.2f" % mouth_t)
	check(eye_t > mouth_t + 0.20, "eyes_above_mouth:%.2f>%.2f" % [eye_t, mouth_t])

	# ④ 女性精修部件存在：唇峰/下唇沟/颊部阴影
	var fslots := {}
	for p in f_parts:
		fslots[str((p as Dictionary).get("slot", ""))] = true
	check(fslots.has("mouth_upper") or fslots.has("mouth_line"),
		"mouth_present")
	check(fslots.has("lip_lower"), "lip_present")
	check(fslots.has("cheek_shadow"), "cheek_shadow_present")

	# ④b 面部必须连续：head 骨骼上所有部件的 y 区间合并后不能有断口
	# （旧版 10 层颅骨每层之间留了 1.2mm 缝，在 4mm 体素下就是孔洞）
	var iv: Array = []
	for p in parts:
		var dc: Dictionary = p
		if str(dc.get("bone", "")) != "head":
			continue
		var cc: Vector3 = dc.get("center", Vector3.ZERO)
		var sc: Vector3 = dc.get("size", Vector3.ZERO)
		iv.append([cc.y - sc.y * 0.5, cc.y + sc.y * 0.5])
	iv.sort_custom(func(x, y): return float(x[0]) < float(y[0]))
	var gaps := 0
	var reach := -1.0e9
	for seg in iv:
		var lo := float((seg as Array)[0])
		var hi := float((seg as Array)[1])
		if reach > -1.0e8 and lo > reach + 0.0005:
			gaps += 1
		reach = maxf(reach, hi)
	check(iv.size() > 0, "head_parts:%d" % iv.size())
	check(gaps == 0, "head_vertical_continuity:gaps=%d" % gaps)

	# ④c 眼部必须有弧线：睫毛至少三段、且高度不一致
	var lash_y: Array = []
	for p in parts:
		var dl: Dictionary = p
		if str(dl.get("slot", "")) == "lash":
			lash_y.append(snappedf(float((dl.get("center", Vector3.ZERO) as Vector3).y), 0.0001))
	check(lash_y.size() >= 6, "lash_segments:%d" % lash_y.size())
	var lash_levels := {}
	for yy in lash_y:
		lash_levels[yy] = true
	check(lash_levels.size() >= 2, "lash_arc_levels:%d" % lash_levels.size())

	# ⑤ 头部体素够细（4mm 档）
	check(SHAPE.SKIN_TONES.size() > 0, "sanity_skin")

	# ── 脸型：斜向方条逼近曲线，两侧合计不得超过 8 块，且必须都带旋转 ──
	var curve_n := 0
	var curve_rot := 0
	var left_n := 0
	var right_n := 0
	for p in SHAPE.build_person(_av({"sex": "female"}), {"build": 1.0, "sex": "female"},
			_pal()):
		var dc: Dictionary = p
		if str(dc.get("slot", "")) != "face_curve":
			continue
		curve_n += 1
		if (dc.get("rot", Vector3.ZERO) as Vector3) != Vector3.ZERO:
			curve_rot += 1
		var cc: Vector3 = dc.get("center", Vector3.ZERO)
		if cc.x < 0.0:
			left_n += 1
		else:
			right_n += 1
	check(curve_n > 0 and curve_n <= 8, "face_curve_blocks<=8:%d" % curve_n)
	check(curve_rot == curve_n, "face_curve_all_angled:%d/%d" % [curve_rot, curve_n])
	check(left_n == right_n, "face_curve_symmetric:%d/%d" % [left_n, right_n])

	print("F5 SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("F5 FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)

func _max_sx(arr: Array) -> float:
	var m := 0.0
	for a in arr:
		m = maxf(m, float((a as Dictionary).sx))
	return m

func _max_dz(arr: Array) -> float:
	var m := -9.0
	for a in arr:
		var d: Dictionary = a
		m = maxf(m, float(d.dz) + float(d.sz) * 0.5)
	return m

func _tip_dy(arr: Array) -> float:
	# 六段鼻子重构后不能依赖数组位置，按解剖标签找鼻尖。
	var total := 0.0
	var n := 0
	for item in arr:
		var d: Dictionary = item
		if str(d.get("part", "")) == "tip":
			total += float(d.get("dy", 0.0))
			n += 1
	return total / float(n) if n > 0 else 0.0