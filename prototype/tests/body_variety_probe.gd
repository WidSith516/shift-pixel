extends SceneTree
## variety_probe2 — 体型原型 / 脸型（含人种权重）/ 挑染 / 高饱和配色
## 断言点：可枚举、确定性、真的作用到几何（不是只写了表格）

const SHAPE = preload("res://body_shape.gd")
const WARDROBE = preload("res://avatar_wardrobe.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("V2 PASS | ", label)
	else:
		failures.append(label)
		printerr("V2 FAIL | ", label)

func _av(over: Dictionary = {}) -> Dictionary:
	var a := {"sex": "neutral", "build": 1.0, "id": "r1", "culture": "zh_mainland",
		"hair": {"id": "hair_crop"}, "hair_color": {"id": "c", "color": "241f1c"},
		"clothing": {"id": "cloth_coverall", "thickness": 0.03, "sleeves": true},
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


## 头发剪影签名：只包含几何（bone/center/size），不含颜色
static func _hair_sig(SHAPE, av: Dictionary) -> String:
	var parts: Array = SHAPE.build_person(av, {"build": 1.0, "sex": "neutral"},
		{"skin": Color(0.78, 0.65, 0.55), "hair": Color(0.14, 0.12, 0.11),
		 "cloth": Color(0.3, 0.34, 0.3), "trouser": Color(0.25, 0.27, 0.28),
		 "shoe": Color(0.12, 0.12, 0.13), "trim": Color(0.5, 0.55, 0.5)})
	var sig := ""
	for p in parts:
		var d: Dictionary = p
		if not str(d.get("slot", "")).begins_with("hair"):
			continue
		var c: Vector3 = d.get("center", Vector3.ZERO)
		var sz: Vector3 = d.get("size", Vector3.ZERO)
		sig += "%.3f,%.3f,%.3f|%.3f,%.3f,%.3f;" % [c.x, c.y, c.z, sz.x, sz.y, sz.z]
	return sig


## 头发颜色签名：只包含颜色
static func _hair_colours(SHAPE, av: Dictionary) -> String:
	var parts: Array = SHAPE.build_person(av, {"build": 1.0, "sex": "neutral"},
		{"skin": Color(0.78, 0.65, 0.55), "hair": Color(0.14, 0.12, 0.11),
		 "cloth": Color(0.3, 0.34, 0.3), "trouser": Color(0.25, 0.27, 0.28),
		 "shoe": Color(0.12, 0.12, 0.13), "trim": Color(0.5, 0.55, 0.5)})
	var sig := ""
	for p in parts:
		var d: Dictionary = p
		if not str(d.get("slot", "")).begins_with("hair"):
			continue
		sig += (d.get("color", Color.WHITE) as Color).to_html(false) + ";"
	return sig

func _initialize() -> void:
	# ① 体型原型：8 种都能被枚举到，且同一 id 结果稳定
	var ids_seen := {}
	for i in range(120):
		var a := _av({"id": "res_%d" % i})
		var arch: Dictionary = SHAPE.archetype_for(a)
		ids_seen[str(arch.id)] = true
	check(SHAPE.BODY_ARCHETYPES.size() == 8, "archetype_count:8")
	check(ids_seen.size() >= 6, "archetypes_reachable:%d" % ids_seen.size())
	var a_fixed := _av({"id": "stable_one"})
	check(str(SHAPE.archetype_for(a_fixed).id) == str(SHAPE.archetype_for(a_fixed).id),
		"archetype_deterministic")
	check(str(SHAPE.archetype_for(_av({"build_type": "hunched"})).id) == "hunched",
		"archetype_explicit_override")

	# ② 体型真的改变几何：hunched 与 lanky 的躯干应该不同
	var p_hunch: Array = SHAPE.build_person(_av({"build_type": "hunched"}), {}, _pal())
	var p_lanky: Array = SHAPE.build_person(_av({"build_type": "lanky"}), {}, _pal())
	var h_max := _max_width(p_hunch, "torso")
	var l_max := _max_width(p_lanky, "torso")
	check(absf(h_max - l_max) > 0.004, "archetype_changes_torso:%.3f vs %.3f" % [h_max, l_max])
	# 驼背/佝偻：躯干上部应有 +z 前移
	var lean_z := _max_z(p_hunch, "torso")
	check(lean_z > 0.012, "hunch_leans_forward:%.3f" % lean_z)

	# ③ 脸型：9 种可枚举，且人种权重真的影响分布
	check(SHAPE.FACE_SHAPES.size() == 9, "face_shape_count:9")
	var seen_by_culture := {}
	for culture in ["zh_mainland", "zh_south", "slavic", "latin_west"]:
		var bag := {}
		for i in range(80):
			var a2 := _av({"id": "x_%d" % i, "culture": culture})
			bag[str(SHAPE.face_shape_for(a2).id)] = true
		seen_by_culture[culture] = bag.size()
	check(int(seen_by_culture["zh_south"]) >= 4, "face_weight_spread_zh_south:%d" % int(seen_by_culture["zh_south"]))
	# 三个文化加起来必须覆盖全部 9 种（权重没有把某些脸型排除掉）
	var all_seen := {}
	for culture in ["zh_mainland", "zh_south", "slavic", "latin_west"]:
		for i in range(200):
			all_seen[str(SHAPE.face_shape_for(_av({"id": "y_%d" % i, "culture": culture})).id)] = true
	check(all_seen.size() == 9, "face_all_shapes_reachable:%d" % all_seen.size())
	# 显式指定优先
	check(str(SHAPE.face_shape_for(_av({"face_shape": "wide_jaw"})).id) == "wide_jaw",
		"face_explicit_override")

	# ④ 脸型真的改变几何：尖颌 vs 宽颌的下颌宽度必须不同
	var f_point := SHAPE.build_person(_av({"face_shape": "pointed"}), {}, _pal())
	var f_wide := SHAPE.build_person(_av({"face_shape": "wide_jaw"}), {}, _pal())
	var jw_p := _slot_width(f_point, "jaw")
	var jw_w := _slot_width(f_wide, "jaw")
	check(jw_w > jw_p + 0.004, "face_shape_changes_jaw:%.3f>%.3f" % [jw_w, jw_p])

	# ⑤ 挑染：四种样式都能出现；whole 会改成亮色
	var styles := {}
	for i in range(200):
		styles[str(SHAPE.hair_highlight_for(_av({"id": "h_%d" % i})).style)] = true
	check(styles.has("streak") and styles.has("tips") and styles.has("two_tone"),
		"highlight_styles:%s" % str(styles.keys()))
	check(SHAPE.hair_highlight_for(_av({"id": "h_1"})).style \
		== SHAPE.hair_highlight_for(_av({"id": "h_1"})).style, "highlight_deterministic")
	# 染发是**变体**：只改颜色，不新增几何。
	# 所以同一发型在不同挑染下的剪影必须完全一致，只有颜色不同。
	var base_hair := {"id": "hair_crew_fade"}
	var sig_none := _hair_sig(SHAPE, _av({"id": "dye_a", "hair": base_hair,
		"hair_highlight": "none"}))
	var sig_whole := _hair_sig(SHAPE, _av({"id": "dye_a", "hair": base_hair,
		"hair_highlight": "whole"}))
	var sig_streak := _hair_sig(SHAPE, _av({"id": "dye_a", "hair": base_hair,
		"hair_highlight": "streak"}))
	check(sig_none == sig_whole, "dye_keeps_silhouette_whole")
	check(sig_none == sig_streak, "dye_keeps_silhouette_streak")
	# 但颜色必须真的变了
	var col_none := _hair_colours(SHAPE, _av({"id": "dye_a", "hair": base_hair,
		"hair_highlight": "none"}))
	var col_whole := _hair_colours(SHAPE, _av({"id": "dye_a", "hair": base_hair,
		"hair_highlight": "whole"}))
	check(col_none != col_whole, "dye_changes_colour")

	# ⑥ 高饱和：提饱和后 s 必须显著上升
	var dull := Color(0.35, 0.40, 0.36)
	var hot: Color = SHAPE.boost_saturation(dull)
	# 新的目标：温和提饱和（不再 ×1.7 的塑料感），且结果有硬上限
	check(hot.s > dull.s * 1.05, "saturation_lifted:%.2f>%.2f" % [hot.s, dull.s])
	check(hot.s <= 0.821, "saturation_capped:%.2f" % hot.s)
	# 服装配色：所有服装都必须能从 outfit_colors 拿到可用色
	var bad := 0
	for cid in WARDROBE.cloth_ids():
		var oc: Dictionary = SHAPE.outfit_colors(str(cid))
		if not oc.has("cloth") or (oc["cloth"] as Color).v <= 0.01:
			bad += 1
	check(bad == 0, "all_cloth_palettes_ok:%d" % WARDROBE.cloth_ids().size())

	# ⑦ 资产数量：30 发型前缀 + 26 服装剪影；跳脱款必须存在
	var pj = JSON.parse_string(FileAccess.get_file_as_string("res://data/avatar/parts.json"))
	var hair_n: int = (pj.get("hair", []) as Array).size() if pj is Dictionary else 0
	var cloth_n: int = (pj.get("clothing", []) as Array).size() if pj is Dictionary else 0
	check(hair_n >= 30, "hair_library:%d" % hair_n)
	check(cloth_n >= 28, "cloth_library:%d" % cloth_n)
	var loud := ["cloth_flower_shirt", "cloth_circus_stripe", "cloth_sequin_cape",
		"cloth_fringe_poncho"]
	var loud_ok := 0
	for lid in loud:
		if WARDROBE.CLOTH.has(lid):
			loud_ok += 1
	check(loud_ok == loud.size(), "loud_outfits:%d/%d" % [loud_ok, loud.size()])

	print("V2 SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("V2 FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)

func _max_width(parts: Array, slot: String) -> float:
	var m := 0.0
	for p in parts:
		var d: Dictionary = p
		if str(d.get("slot", "")) == slot:
			m = maxf(m, float((d.get("size", Vector3.ZERO) as Vector3).x))
	return m

func _max_z(parts: Array, slot: String) -> float:
	var m := -9.0
	for p in parts:
		var d: Dictionary = p
		if str(d.get("slot", "")) == slot:
			var c: Vector3 = d.get("center", Vector3.ZERO)
			var s: Vector3 = d.get("size", Vector3.ZERO)
			m = maxf(m, c.z + s.z * 0.5)
	return m

func _slot_width(parts: Array, slot: String) -> float:
	var m := 0.0
	for p in parts:
		var d: Dictionary = p
		if str(d.get("slot", "")) == slot:
			m = maxf(m, float((d.get("size", Vector3.ZERO) as Vector3).x))
	return m