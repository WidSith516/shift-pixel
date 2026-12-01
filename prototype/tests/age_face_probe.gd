extends SceneTree
## age_face_probe — 脸必须随年龄与体型变化，不能人人可爱。
## 断言：年龄确定性、分布偏年轻、年轻/年老的五官差异方向正确、
## 体型（敦实/瘦高）确实影响脸。

const SHAPE = preload("res://body_shape.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("AG PASS | ", label)
	else:
		failures.append(label)
		printerr("AG FAIL | ", label)

func _av(over: Dictionary = {}) -> Dictionary:
	var a := {"sex": "neutral", "build": 1.0, "id": "ag1", "culture": "zh_mainland",
		"hair": {"id": "hair_crop"}, "hair_color": {"id": "c", "color": "241f1c"},
		"hair_highlight": "none",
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
	# ① 年龄确定性 + 分布偏年轻
	check(SHAPE.age_for(_av({"id": "x1"})) == SHAPE.age_for(_av({"id": "x1"})),
		"age_deterministic")
	check(SHAPE.age_for(_av({"age_ratio": 0.95})) > 0.9, "age_explicit_override")
	var young_n := 0
	var old_n := 0
	for i in range(200):
		var ag: float = SHAPE.age_for(_av({"id": "a_%d" % i}))
		if ag < 0.35:
			young_n += 1
		elif ag > 0.60:
			old_n += 1
	check(young_n > old_n, "young_is_majority:%d_vs_%d" % [young_n, old_n])
	check(old_n > 0, "old_cohort_exists:%d" % old_n)

	# ② 年轻 vs 年老：五官差异方向必须正确
	var young_av := _av({"age_ratio": 0.05})
	var old_av := _av({"age_ratio": 0.95})
	var py: Array = SHAPE.build_person(young_av, {}, _pal())
	var po: Array = SHAPE.build_person(old_av, {}, _pal())
	var ey_y := _slot_w(py, "sclera")
	var ey_o := _slot_w(po, "sclera")
	check(ey_y > ey_o * 1.10, "young_eyes_bigger:%.4f>%.4f" % [ey_y, ey_o])
	check(_has(py, "eye_glint"), "young_has_glint")
	check(_has(py, "cheek_shadow"), "young_has_blush")
	check(not _has(po, "cheek_shadow"), "old_has_no_blush")
	check(_has(po, "eye_bag"), "old_has_eye_bag")
	check(not _has(py, "eye_bag"), "young_has_no_eye_bag")
	check(_has(po, "eyelid_hood"), "old_has_hooded_lid")
	check(_has(po, "crease"), "old_has_wrinkles")
	check(not _has(py, "crease"), "young_has_no_wrinkles")
	# 眉毛随年龄加重
	var brow_o := _slot_h(po, "brow")
	var brow_y := _slot_h(py, "brow")
	check(brow_o > brow_y, "old_brows_heavier:%.4f>%.4f" % [brow_o, brow_y])

	# ③ 体型影响脸：敦实 vs 瘦高的眼宽必须不同（plump 修正）
	var p_stock: Array = SHAPE.build_person(_av({"id": "bt1", "build_type": "stocky",
		"age_ratio": 0.3}), {}, _pal())
	var p_lanky: Array = SHAPE.build_person(_av({"id": "bt1", "build_type": "lanky",
		"age_ratio": 0.3}), {}, _pal())
	check(absf(_slot_w(p_stock, "sclera") - _slot_w(p_lanky, "sclera")) > 0.0001,
		"build_affects_face:%.4f_vs_%.4f"
		% [_slot_w(p_stock, "sclera"), _slot_w(p_lanky, "sclera")])

	# ④ 中年不该出现"可爱腮红"，但也不该满是皱纹
	var mid: Array = SHAPE.build_person(_av({"age_ratio": 0.45}), {}, _pal())
	check(not _has(mid, "cheek_shadow"), "midlife_no_blush")
	check(not _has(mid, "crease"), "midlife_no_wrinkles")

	print("AG SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("AG FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)

func _has(parts: Array, slot: String) -> bool:
	for p in parts:
		if str((p as Dictionary).get("slot", "")) == slot:
			return true
	return false

func _slot_w(parts: Array, slot: String) -> float:
	var m := 0.0
	for p in parts:
		var d: Dictionary = p
		if str(d.get("slot", "")) == slot:
			m = maxf(m, float((d.get("size", Vector3.ZERO) as Vector3).x))
	return m

func _slot_h(parts: Array, slot: String) -> float:
	var m := 0.0
	for p in parts:
		var d: Dictionary = p
		if str(d.get("slot", "")) == slot:
			m = maxf(m, float((d.get("size", Vector3.ZERO) as Vector3).y))
	return m