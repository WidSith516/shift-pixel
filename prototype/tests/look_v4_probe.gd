extends SceneTree
## look_v4_probe — 肤色 / 美型感 / 眉形分段差异
## 对应三条用户要求，每条都要有可测证据。

const SHAPE = preload("res://body_shape.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("L4 PASS | ", label)
	else:
		failures.append(label)
		printerr("L4 FAIL | ", label)

func _av(over: Dictionary = {}) -> Dictionary:
	var a := {"sex": "neutral", "build": 1.0, "id": "l1", "culture": "zh_mainland",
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
	# ① 肤色：8 档，四种文化都能取到多种；同一角色稳定
	check(SHAPE.SKIN_TONES.size() == 8, "skin_tone_count:8")
	var seen_all := {}
	var per_culture := {}
	for culture in ["zh_mainland", "zh_south", "slavic", "latin_west"]:
		var bag := {}
		for i in range(120):
			var c: Color = SHAPE.skin_tone_for(_av({"id": "s_%d" % i, "culture": culture}))
			bag[c.to_html(false)] = true
			seen_all[c.to_html(false)] = true
		per_culture[culture] = bag.size()
	check(seen_all.size() >= 7, "skin_variety_global:%d" % seen_all.size())
	check(int(per_culture["zh_south"]) >= 4, "skin_variety_zh_south:%d" % int(per_culture["zh_south"]))
	check(int(per_culture["slavic"]) >= 3, "skin_variety_slavic:%d" % int(per_culture["slavic"]))
	var s1: Color = SHAPE.skin_tone_for(_av({"id": "stable"}))
	var s2: Color = SHAPE.skin_tone_for(_av({"id": "stable"}))
	check(s1 == s2, "skin_deterministic")
	# 肤色真的进几何：parts 里的 head 颜色必须等于这个肤色
	var parts_skin: Array = SHAPE.build_person(_av({"id": "skin_geo"}), {}, _pal())
	var want: Color = SHAPE.skin_tone_for(_av({"id": "skin_geo"}))
	var got := Color()
	for p in parts_skin:
		var d: Dictionary = p
		if str(d.get("slot", "")) == "head":
			got = d.get("color", Color.WHITE)
			break
	check(got.is_equal_approx(want), "skin_applied_to_geometry:%s/%s" % [got.to_html(false), want.to_html(false)])

	# ② 美型感：五个维度都存在且在合理区间；不同角色有差异
	var aes1: Dictionary = SHAPE.aesthetic_params(_av({"id": "b1"}))
	var aes2: Dictionary = SHAPE.aesthetic_params(_av({"id": "b2"}))
	check(aes1.has("symmetry") and aes1.has("feature") and aes1.has("smooth")
		and aes1.has("sharp") and aes1.has("lash") and aes1.has("youth"),
		"aesthetic_dims")
	check(absf(float(aes1.feature) - float(aes2.feature)) > 0.0, "aesthetic_varies")
	check(float(aes1.symmetry) >= 0.86 and float(aes1.symmetry) <= 1.0,
		"symmetry_range:%.2f" % float(aes1.symmetry))
	# 纹路由 youth 驱动，而且"干净的脸"必须是默认。
	# 旧实现让约 45% 的角色自动带额纹与法令纹，这正是"年龄都偏大"的根因。
	var aged_n := 0
	var aged_creased := 0
	var clean_n := 0
	var clean_creased := 0
	for i in range(60):
		var a := _av({"id": "w_%d" % i})
		var ap: Dictionary = SHAPE.aesthetic_params(a)
		var pp: Array = SHAPE.build_person(a, {}, _pal())
		var n := 0
		for prt in pp:
			if str((prt as Dictionary).get("slot", "")) == "crease":
				n += 1
		if float(ap.youth) < 0.47:
			aged_n += 1
			if n > 0:
				aged_creased += 1
		elif float(ap.youth) > 0.62:
			clean_n += 1
			if n > 0:
				clean_creased += 1
	check(aged_n > 0, "aged_cohort_exists:%d" % aged_n)
	check(aged_creased > 0, "aged_faces_have_creases:%d/%d" % [aged_creased, aged_n])
	check(clean_n > 0, "clean_cohort_exists:%d" % clean_n)
	check(clean_creased == 0, "clean_faces_have_no_creases:%d" % clean_creased)
	check(clean_n > aged_n * 2, "clean_is_majority:%d_vs_%d" % [clean_n, aged_n])
	# 旧版用 symmetry 参数把左右眼错开最多 4mm，在 4mm 体素下直接读成"歪脸"，
	# 用户明确要求不扭曲、左右对称。所以这里改为断言：任何角色两眼都必须完全等高。
	var asym_bad := 0
	var eye_checked := 0
	for i in range(40):
		var a2 := _av({"id": "as_%d" % i})
		var pp2: Array = SHAPE.build_person(a2, {}, _pal())
		# 现在每只眼是 7 段镜片，按左右两侧质心比较高低
		var sum_l := 0.0
		var n_l := 0
		var sum_r := 0.0
		var n_r := 0
		for prt in pp2:
			var d2: Dictionary = prt
			if str(d2.get("slot", "")) != "sclera":
				continue
			var c2: Vector3 = d2.get("center", Vector3.ZERO)
			if c2.x < 0.0:
				sum_l += c2.y
				n_l += 1
			else:
				sum_r += c2.y
				n_r += 1
		if n_l > 0 and n_r > 0:
			eye_checked += 1
			if absf(sum_l / float(n_l) - sum_r / float(n_r)) > 0.0003:
				asym_bad += 1
	check(eye_checked > 0, "eyes_measured:%d" % eye_checked)
	check(asym_bad == 0, "no_eye_height_offset:%d" % asym_bad)

	# ③ 眉形：8 种样式的分段几何必须真的不同
	check(SHAPE.BROW_STYLES.size() == 8, "brow_style_count:8")
	var signatures := {}
	for bid in SHAPE.BROW_STYLES.keys():
		var sig := ""
		for seg in SHAPE.brow_segments(str(bid), 0.014):
			var s: Dictionary = seg
			sig += "%.3f,%.3f;" % [float(s.dx), float(s.dy)]
		signatures[sig] = true
	check(signatures.size() >= 7, "brow_signatures:%d" % signatures.size())
	# 弓形眉必须有 3 段（中间抬峰），剑眉必须两段
	check(SHAPE.brow_segments("arched", 0.014).size() >= 3, "arched_three_segments")
	check(SHAPE.brow_segments("angled", 0.014).size() == 2, "angled_two_segments")
	# 眉高差：worried 的内端必须比外端高
	var wseg: Array = SHAPE.brow_segments("worried", 0.014)
	check(float((wseg[0] as Dictionary).dy) > float((wseg[1] as Dictionary).dy),
		"worried_inner_higher")

	print("L4 SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("L4 FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)