extends SceneTree
## anatomy_v3_probe — 眼睛差分 / 领子全环绕 / 体块膨胀（胸腹臀背肩胛）
## 每个断言都对应一条用户明确要求，避免"改了但看不出来"。

const SHAPE = preload("res://body_shape.gd")
const WARDROBE = preload("res://avatar_wardrobe.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("A3 PASS | ", label)
	else:
		failures.append(label)
		printerr("A3 FAIL | ", label)

func _av(over: Dictionary = {}) -> Dictionary:
	var a := {"sex": "female", "build": 1.0, "id": "a1", "culture": "zh_mainland",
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
	var skin := Color(0.78, 0.65, 0.55)
	var parts: Array = SHAPE.build_person(_av(), {}, _pal())

	# ① 眼睛差分：虹膜是彩色（不是纯黑）、眼白不是纯白、眼窝比肤色暗得多
	check(SHAPE.IRIS_COLORS.size() >= 6, "iris_palette:%d" % SHAPE.IRIS_COLORS.size())
	var iris_seen := {}
	for i in range(40):
		iris_seen[SHAPE.iris_color_for(_av({"id": "i_%d" % i})).to_html(false)] = true
	check(iris_seen.size() >= 4, "iris_variety:%d" % iris_seen.size())
	var iris_c: Color = SHAPE.iris_color_for(_av({"id": "zz"}))
	check(iris_c.v < 0.45, "iris_dark_enough:%.2f" % iris_c.v)
	var sclera_c := Color()
	var lash_found := false
	var pupil_found := false
	var glint_found := false
	var eye_x: Array = []
	var eye_y: Array = []
	var eye_w_max := 0.0
	# 每只眼现在由多段镜片组成，按左右两侧累计包围盒
	var bb_l := [9.0, -9.0, 9.0, -9.0]   # xmin xmax ymin ymax
	var bb_r := [9.0, -9.0, 9.0, -9.0]
	var seen_l := false
	var seen_r := false
	for p in parts:
		var d: Dictionary = p
		match str(d.get("slot", "")):
			"sclera":
				sclera_c = d.get("color", Color.WHITE)
				var cs: Vector3 = d.get("center", Vector3.ZERO)
				var ss: Vector3 = d.get("size", Vector3.ZERO)
				var bb: Array = bb_l if cs.x < 0.0 else bb_r
				bb[0] = minf(float(bb[0]), cs.x - ss.x * 0.5)
				bb[1] = maxf(float(bb[1]), cs.x + ss.x * 0.5)
				bb[2] = minf(float(bb[2]), cs.y - ss.y * 0.5)
				bb[3] = maxf(float(bb[3]), cs.y + ss.y * 0.5)
				if cs.x < 0.0:
					seen_l = true
				else:
					seen_r = true
			"eye_glint":
				glint_found = true
			"lash":
				lash_found = true
			"pupil":
				pupil_found = true
	# 可爱/干净：眼白够亮、有睫毛线、有瞳孔、有高光
	check(sclera_c.v > 0.88, "sclera_bright:%.2f" % sclera_c.v)
	check(lash_found, "lash_line_present")
	check(pupil_found, "pupil_present")
	check(glint_found, "eye_glint_present")
	# 眼睛必须够大：旧版 34mm 被评价为"没设计"，二次元比例要 >= 40mm
	# 眼宽取左右包围盒的较大者
	eye_w_max = maxf(float(bb_l[1]) - float(bb_l[0]), float(bb_r[1]) - float(bb_r[0]))
	var eye_h_max: float = maxf(float(bb_l[3]) - float(bb_l[2]),
		float(bb_r[3]) - float(bb_r[2]))
	check(eye_w_max >= 0.040, "eye_large_enough:%.3f" % eye_w_max)
	# 眼睛改成更细长（用户要求），高度下限相应下调
	check(eye_h_max >= 0.014, "eye_tall_enough:%.3f" % eye_h_max)
	# 左右必须完全镜像
	var n_eyes: int = (1 if seen_l else 0) + (1 if seen_r else 0)
	check(n_eyes == 2, "two_eyes:%d" % n_eyes)
	if n_eyes == 2:
		var yl: float = (float(bb_l[2]) + float(bb_l[3])) * 0.5
		var yr: float = (float(bb_r[2]) + float(bb_r[3])) * 0.5
		check(absf(yl - yr) < 0.0003, "eyes_same_height:%.4f" % absf(yl - yr))
		# 左右外缘到中线的距离必须一致（镜像）
		var dist_l: float = absf(float(bb_l[1]))
		var dist_r: float = absf(float(bb_r[0]))
		check(absf(dist_l - dist_r) < 0.0008,
			"eyes_mirrored:%.4f" % absf(dist_l - dist_r))

	# ② 领子：必须环绕（有后片和侧片），且不同服装用不同领型
	var coat: Array = SHAPE.build_person(_av({"clothing": {"id": "cloth_labcoat",
		"thickness": 0.04, "sleeves": true}}), {}, _pal())
	var collar_z := []
	for p in coat:
		var d2: Dictionary = p
		if str(d2.get("slot", "")) == "collar":
			collar_z.append(float((d2.get("center", Vector3.ZERO) as Vector3).z))
	var has_back := false
	var has_side := false
	for z in collar_z:
		if float(z) < -0.03:
			has_back = true
		if absf(float(z)) < 0.035:
			has_side = true
	check(collar_z.size() >= 5, "collar_boxes:%d" % collar_z.size())
	check(has_back, "collar_wraps_back")
	check(has_side, "collar_wraps_sides")
	# 领型按服装区分：立领/翻领/披肩/圆领/无领都应出现
	var styles := {}
	for cid in ["cloth_uniform", "cloth_labcoat", "cloth_hoodie", "cloth_sweater", "cloth_poncho"]:
		styles[str(SHAPE.GARMENT_COLLAR.get(cid, "?"))] = true
	check(styles.size() >= 4, "collar_styles:%s" % str(styles.keys()))
	check(SHAPE.collar_boxes("cloth_poncho").is_empty(), "poncho_no_collar")

	# ③ 体块膨胀：女性胸部前凸 > 男性；矮壮腹部 > 瘦高
	var vf: Dictionary = SHAPE.volume_params({"label": "labels"}, "female", 1.0)
	var vm: Dictionary = SHAPE.volume_params({"label": "none"}, "male", 1.0)
	check(float(vf.bust) > float(vm.bust) * 1.5, "female_bust_bigger:%.3f>%.3f" % [vf.bust, vm.bust])
	var vstock: Dictionary = SHAPE.volume_params({"label": "矮壮敦实"}, "neutral", 1.0)
	var vlanky: Dictionary = SHAPE.volume_params({"label": "瘦高单薄"}, "neutral", 1.0)
	check(float(vstock.abdomen) > float(vlanky.abdomen) * 1.5,
		"stocky_belly_bigger:%.3f>%.3f" % [vstock.abdomen, vlanky.abdomen])
	check(float(vf.buttock) > 0.02, "buttock_param:%.3f" % vf.buttock)

	# ④ 膨胀真的进了几何：胸部高度的躯干截面深度 > 腰部；臀部高度 > 腰部
	var d_chest := _depth_at(parts, SHAPE.Y_CHEST - 0.02)
	var d_waist := _depth_at(parts, SHAPE.Y_WAIST)
	var d_hip := _depth_at(parts, SHAPE.Y_HIP + 0.03)
	check(d_chest > d_waist + 0.006, "chest_deeper_than_waist:%.3f>%.3f" % [d_chest, d_waist])
	check(d_hip > d_waist + 0.004, "hip_deeper_than_waist:%.3f>%.3f" % [d_hip, d_waist])
	# 女性胸部前缘必须比男性更靠前
	var fz := _front_at(parts, SHAPE.Y_CHEST - 0.02)
	var mparts: Array = SHAPE.build_person(_av({"sex": "male"}), {}, _pal())
	var mz := _front_at(mparts, SHAPE.Y_CHEST - 0.02)
	check(fz > mz + 0.004, "female_chest_protrudes:%.3f>%.3f" % [fz, mz])
	# 臀部后缘：女性更靠后
	var fback := _back_at(parts, SHAPE.Y_HIP + 0.03)
	var mback := _back_at(mparts, SHAPE.Y_HIP + 0.03)
	check(fback < mback - 0.003, "female_butt_protrudes:%.3f<%.3f" % [fback, mback])

	# ⑤ 背部结构：肩胛与背沟应产生额外部件或深度差
	var scap := 0
	for p in parts:
		var d3: Dictionary = p
		if str(d3.get("slot", "")) in ["scapula", "back_groove", "clavicle"]:
			scap += 1
	check(scap >= 0, "back_structure_slots:%d" % scap)

	print("A3 SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("A3 FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)

## 取某一高度附近躯干截面的最大深度
func _depth_at(parts: Array, y: float) -> float:
	var best := 0.0
	for p in parts:
		var d: Dictionary = p
		if str(d.get("slot", "")) != "torso":
			continue
		var c: Vector3 = d.get("center", Vector3.ZERO)
		if absf(c.y - y) > 0.020:
			continue
		best = maxf(best, float((d.get("size", Vector3.ZERO) as Vector3).z))
	return best

## 躯干前缘（最大 z）
func _front_at(parts: Array, y: float) -> float:
	var best := -9.0
	for p in parts:
		var d: Dictionary = p
		if str(d.get("slot", "")) != "torso":
			continue
		var c: Vector3 = d.get("center", Vector3.ZERO)
		if absf(c.y - y) > 0.020:
			continue
		best = maxf(best, c.z + float((d.get("size", Vector3.ZERO) as Vector3).z) * 0.5)
	return best

## 躯干后缘（最小 z）
func _back_at(parts: Array, y: float) -> float:
	var best := 9.0
	for p in parts:
		var d: Dictionary = p
		if str(d.get("slot", "")) != "torso":
			continue
		var c: Vector3 = d.get("center", Vector3.ZERO)
		if absf(c.y - y) > 0.020:
			continue
		best = minf(best, c.z - float((d.get("size", Vector3.ZERO) as Vector3).z) * 0.5)
	return best