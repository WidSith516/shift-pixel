extends SceneTree
## avatar_variety_probe — 角色个性化是否真的落到几何上（headless）。
## 断言：
##  1. 一班角色里性别/发型/服装/肥瘦四轴都有多种取值
##  2. 同一角色换套档案（sex/build）后骨架宽度真的变
##  3. 14 种发型都能被 build_person 产出（无空剪影）
##  4. 6 种服装廓形都能产出额外部件
##  5. build_rig 的包围盒随肥瘦变化，身高随比例变化
const AV = preload("res://voxel_avatar.gd")
const SHAPE = preload("res://body_shape.gd")
const FACT = preload("res://resident_factory.gd")
const BAKED_PATH := "res://data/avatar/baked_parts.json"

func _load_baked() -> Dictionary:
	if not FileAccess.file_exists(BAKED_PATH):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(BAKED_PATH))
	return parsed if parsed is Dictionary else {}

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("AV PASS | ", label)
	else:
		failures.append(label)
		printerr("AV FAIL | ", label)

func _initialize() -> void:
	var f = FACT.new()
	f.setup(20261112)
	var roster: Array = f.make_roster(12, 20261112)
	var sexes := {}
	var hairs := {}
	var cloths := {}
	var builds := {}
	for p in roster:
		var a: Dictionary = (p as Dictionary).get("avatar", {})
		sexes[str(a.get("sex", "?"))] = true
		hairs[str((a.get("hair", {}) as Dictionary).get("id", "?"))] = true
		cloths[str((a.get("clothing", {}) as Dictionary).get("id", "?"))] = true
		builds[snappedf(float(a.get("build", 1.0)), 0.05)] = true
	check(sexes.size() >= 2, "sex_variety:%d" % sexes.size())
	check(hairs.size() >= 5, "hair_variety:%d" % hairs.size())
	check(cloths.size() >= 3, "cloth_variety:%d" % cloths.size())
	check(builds.size() >= 4, "build_variety:%d" % builds.size())

	# 每一个发型都必须有比"帽壳"更具体的剪影（部件数 ≥ 2）
	var hair_all := {}
	for hid in ["hair_shaved", "hair_crop", "hair_part", "hair_bowl", "hair_long_straight",
			"hair_long_wavy", "hair_ponytail", "hair_bun", "hair_braid", "hair_curly",
			"hair_hood", "hair_undercut", "hair_grey_streak", "hair_tied_low",
			"hair_bob", "hair_topknot", "hair_headscarf"]:
		var pal := {"skin": Color("95897c"), "cloth": Color("5f6f68"),
			"trouser": Color("43504c"), "shoe": Color("2a2c2d"), "hair": Color("241f1c"),
			"gauze": Color("dcd8c6")}
		var av := {"hair": {"id": hid}, "clothing": {"id": "cloth_coverall"},
			"proportions": {"shoulder_mult": 1.0, "hip_mult": 1.0, "limb_mult": 1.0}}
		var parts: Array = SHAPE.build_person(av, {"build": 1.0, "sex": "neutral"}, pal)
		var hair_n := 0
		for prt in parts:
			if str((prt as Dictionary).get("slot", "")).begins_with("hair") or str(prt.get("slot", "")) == "hood":
				hair_n += 1
		hair_all[hid] = hair_n
		# 剃光/兜帽本来就只有一层（贴皮或罩壳），其余发型必须有两块以上
		var min_parts := 1 if hid in ["hair_shaved", "hair_hood"] else 2
		check(hair_n >= min_parts, "hair_parts:%s=%d" % [hid, hair_n])
	check(hair_all.size() >= 14, "hair_catalog:%d" % hair_all.size())

	# 服装廓形：每种衣服都要有自己专属的槽位
	var cloth_slots := {}
	for cid in ["cloth_coverall", "cloth_jacket", "cloth_coat_long", "cloth_apron",
			"cloth_layered", "cloth_loose", "cloth_tunic", "cloth_vest",
			"cloth_overalls", "cloth_coat_short"]:
		var pal2 := {"skin": Color("95897c"), "cloth": Color("5f6f68"),
			"trouser": Color("43504c"), "shoe": Color("2a2c2d"), "hair": Color("241f1c"),
			"gauze": Color("dcd8c6")}
		var av2 := {"hair": {"id": "hair_crop"}, "clothing": {"id": cid},
			"proportions": {"shoulder_mult": 1.0, "hip_mult": 1.0, "limb_mult": 1.0}}
		var ps: Array = SHAPE.build_person(av2, {"build": 1.0, "sex": "neutral"}, pal2)
		var slots := {}
		for prt in ps:
			slots[str((prt as Dictionary).get("slot", ""))] = true
		cloth_slots[cid] = slots.size()
		check(slots.size() >= 6, "cloth_slots:%s=%d" % [cid, slots.size()])

	# 体型：同样的角色，build 0.86 / 1.22 的包围盒宽度必须不同
	var builder = AV.new()
	var base_av := {"hair": {"id": "hair_crop"}, "clothing": {"id": "cloth_coverall"},
		"proportions": {"shoulder_mult": 1.05, "hip_mult": 1.0, "limb_mult": 1.0},
		"sex": "male"}
	builder.build_rig(base_av, {"build": 0.86}, "idle", 0.035)
	var w_slim: float = float(builder.last_stats.get("width_m", 0.0))
	builder.build_rig(base_av, {"build": 1.22}, "idle", 0.035)
	var w_heavy: float = float(builder.last_stats.get("width_m", 0.0))
	check(w_heavy > w_slim + 0.01, "build_changes_width:%.3f>%.3f" % [w_heavy, w_slim])
	builder.build_rig(base_av, {"build": 1.0, "sex": "female"}, "idle", 0.035)
	var w_f: float = float(builder.last_stats.get("width_m", 0.0))
	builder.build_rig(base_av, {"build": 1.0, "sex": "male"}, "idle", 0.035)
	var w_m: float = float(builder.last_stats.get("width_m", 0.0))
	check(absf(w_f - w_m) > 0.004, "sex_changes_shoulder:%.3f vs %.3f" % [w_f, w_m])

	# 参数化骨架：身高/腿长/臂长必须真的改变包围盒与关节位置
	var tall_av: Dictionary = base_av.duplicate(true)
	tall_av["proportions"] = {"height_m": 1.86, "leg_h": 0.72, "arm_h": 0.62,
		"shoulder_mult": 1.0, "hip_mult": 1.0, "limb_mult": 1.0, "chest_mult": 1.0}
	var short_av: Dictionary = base_av.duplicate(true)
	short_av["proportions"] = {"height_m": 1.54, "leg_h": 0.54, "arm_h": 0.51,
		"shoulder_mult": 1.0, "hip_mult": 1.0, "limb_mult": 1.0, "chest_mult": 1.0}
	builder.build_rig(tall_av, {"build": 1.0}, "idle", 0.035)
	var h_tall: float = float(builder.last_stats.get("height_m", 0.0))
	builder.build_rig(short_av, {"build": 1.0}, "idle", 0.035)
	var h_short: float = float(builder.last_stats.get("height_m", 0.0))
	check(h_tall > h_short + 0.12, "height_applied:%.2f>%.2f" % [h_tall, h_short])
	var spec_tall: Dictionary = SHAPE.rig_spec_for(SHAPE.skeleton_params(tall_av, {"build": 1.0}))
	var spec_short: Dictionary = SHAPE.rig_spec_for(SHAPE.skeleton_params(short_av, {"build": 1.0}))
	var hip_tall: float = float((spec_tall["hips"] as Dictionary).joint.y)
	var hip_short: float = float((spec_short["hips"] as Dictionary).joint.y)
	check(absf(hip_tall - hip_short) > 0.02, "skeleton_hip_follows_height:%.3f vs %.3f" % [hip_tall, hip_short])
	# 骨架关节与部件中心必须同处一套坐标（腿长缩放后仍对齐）
	var leg_ok := true
	for pair in [["thigh_l", -0.088], ["shin_l", -0.088], ["foot_l", -0.088]]:
		var bone := str(pair[0])
		if not spec_tall.has(bone):
			leg_ok = false
	check(leg_ok, "skeleton_has_leg_joints")

	# 烘库：程序化先生成、再固化成 JSON 资产库（tools/bake_avatar_parts.gd）
	var baked := _load_baked()
	check(not baked.is_empty(), "baked_library_exists")
	var entries: Array = baked.get("entries", [])
	check(entries.size() >= 20, "baked_entries:%d" % entries.size())
	var baked_hair := {}
	var baked_ok := true
	for e in entries:
		var d: Dictionary = e
		baked_hair[str(d.get("hair", ""))] = true
		if (d.get("parts", []) as Array).size() < 50:
			baked_ok = false
	check(baked_ok, "baked_parts_complete")
	check(baked_hair.size() >= 5, "baked_hair_variety:%d" % baked_hair.size())

	# 肩线不得高于下巴：用户反馈"双肩太高、不能超过头"
	var pal3 := {"skin": Color("95897c"), "cloth": Color("5f6f68"), "trouser": Color("43504c"),
		"shoe": Color("2a2c2d"), "hair": Color("241f1c"), "gauze": Color("dcd8c6")}
	var av3 := {"hair": {"id": "hair_crop"}, "clothing": {"id": "cloth_coverall"},
		"proportions": {"shoulder_mult": 1.0, "hip_mult": 1.0, "limb_mult": 1.0, "chest_mult": 1.0}}
	var parts3: Array = SHAPE.build_person(av3, {"build": 1.0, "sex": "neutral"}, pal3)
	var shoulder_top := -9.0
	var head_bottom := 9.0
	for prt in parts3:
		var d3: Dictionary = prt
		var slot3 := str(d3.get("slot", ""))
		var c3: Vector3 = d3.get("center", Vector3.ZERO)
		var s3: Vector3 = d3.get("size", Vector3.ZERO)
		if slot3 in ["deltoid", "trapezius", "torso"]:
			shoulder_top = maxf(shoulder_top, c3.y + s3.y * 0.5)
		if slot3 in ["head", "jaw"]:
			head_bottom = minf(head_bottom, c3.y - s3.y * 0.5)
	check(shoulder_top < head_bottom - 0.02,
		"shoulder_below_head:%.3f<%.3f" % [shoulder_top, head_bottom])

	# 手臂顶端必须顶到肩线（用户反馈：肩隆起成包、手臂最高不超过肩）
	var arm_top := -9.0
	var shoulder_mass_top := -9.0
	for prt in parts3:
		var d8: Dictionary = prt
		var b8 := str(d8.get("bone", ""))
		var slot8 := str(d8.get("slot", ""))
		var c8: Vector3 = d8.get("center", Vector3.ZERO)
		var s8: Vector3 = d8.get("size", Vector3.ZERO)
		if b8 == "upperarm_l" or b8 == "upperarm_r":
			arm_top = maxf(arm_top, c8.y + s8.y * 0.5)
		if slot8 in ["deltoid", "trapezius"]:
			shoulder_mass_top = maxf(shoulder_mass_top, c8.y + s8.y * 0.5)
	check(arm_top >= shoulder_mass_top - 0.002,
		"arm_top_reaches_shoulder:%.3f>=%.3f" % [arm_top, shoulder_mass_top])

	# 矮个子也要对齐：身高缩放必须同时作用于手臂关节，否则躯干缩短、手臂留在原高度
	# （表现为"肩在上、手臂飞出"——这正是用户看到的隆肩）。
	var short_body := {"build": 0.9, "sex": "female"}
	var short_av2 := {"hair": {"id": "hair_crop"}, "clothing": {"id": "cloth_coverall"},
		"sex": "female", "build": 0.9,
		"proportions": {"height_m": 1.55, "leg_h": 0.60, "arm_h": 0.55,
			"shoulder_mult": 1.0, "hip_mult": 1.0, "limb_mult": 1.0, "chest_mult": 1.0}}
	var sp: Array = SHAPE.build_person(short_av2, short_body, pal3)
	var s_arm_top := -9.0
	var s_shoulder_top := -9.0
	var s_head_bottom := 9.0
	for prt in sp:
		var dn: Dictionary = prt
		var bn := str(dn.get("bone", ""))
		var sn := str(dn.get("slot", ""))
		var cn: Vector3 = dn.get("center", Vector3.ZERO)
		var zn: Vector3 = dn.get("size", Vector3.ZERO)
		if bn == "upperarm_l" or bn == "upperarm_r":
			s_arm_top = maxf(s_arm_top, cn.y + zn.y * 0.5)
		if sn in ["deltoid", "trapezius"]:
			s_shoulder_top = maxf(s_shoulder_top, cn.y + zn.y * 0.5)
		if sn in ["head", "jaw"]:
			s_head_bottom = minf(s_head_bottom, cn.y - zn.y * 0.5)
	check(absf(s_arm_top - s_shoulder_top) < 0.03,
		"short_avatar_arm_aligned:arm=%.3f shoulder=%.3f" % [s_arm_top, s_shoulder_top])
	check(s_arm_top < s_head_bottom, "short_avatar_arm_below_head:%.3f<%.3f"
		% [s_arm_top, s_head_bottom])

	# 三段锥体躯干：切片足够细（否则又回到"叠盘子"）
	var torso_n := 0
	for prt in parts3:
		if str((prt as Dictionary).get("slot", "")) == "torso":
			torso_n += 1
	check(torso_n >= 30, "torso_slices_fine:%d" % torso_n)

	# 手臂与躯干的横向缝隙：不能出现"手臂浮在体外"
	var torso_half := 0.0
	var arm_inner := 9.0
	for prt in parts3:
		var d4: Dictionary = prt
		var slot4 := str(d4.get("slot", ""))
		var c4: Vector3 = d4.get("center", Vector3.ZERO)
		var s4: Vector3 = d4.get("size", Vector3.ZERO)
		if slot4 == "torso" and absf(c4.y - 1.28) < 0.06:
			torso_half = maxf(torso_half, s4.x * 0.5)
		# 有袖衣物会把上臂归到 "sleeve" 槽，两槽都要算，否则测不到手臂
		if slot4 in ["arm", "sleeve"] and c4.x > 0.0:
			arm_inner = minf(arm_inner, c4.x - s4.x * 0.5)
	check(arm_inner - torso_half < 0.035,
		"arm_torso_no_gap:inner=%.3f torso=%.3f" % [arm_inner, torso_half])

	# 髋与大腿必须有重叠（不能断开）
	var thigh_top := -9.0
	var hip_bottom := 9.0
	for prt in parts3:
		var d5: Dictionary = prt
		var b5 := str(d5.get("bone", ""))
		var c5: Vector3 = d5.get("center", Vector3.ZERO)
		var s5: Vector3 = d5.get("size", Vector3.ZERO)
		if b5 == "thigh_l" or b5 == "thigh_r":
			thigh_top = maxf(thigh_top, c5.y + s5.y * 0.5)
		if b5 == "hips":
			hip_bottom = minf(hip_bottom, c5.y - s5.y * 0.5)
	check(thigh_top >= hip_bottom - 0.02,
		"thigh_overlaps_hip:%.3f>=%.3f" % [thigh_top, hip_bottom])

	# 服装独立配色：10 套衣服至少 8 种明显不同的颜色
	var cols: Array = []
	for cid2 in ["cloth_coverall", "cloth_jacket", "cloth_coat_long", "cloth_apron",
			"cloth_layered", "cloth_loose", "cloth_tunic", "cloth_vest",
			"cloth_overalls", "cloth_coat_short"]:
		var oc: Dictionary = SHAPE.outfit_colors(cid2)
		cols.append(oc.get("cloth", Color.BLACK))
	var distinct := 0
	for i in range(cols.size()):
		var uniq := true
		for j in range(i):
			var a: Color = cols[i]
			var b: Color = cols[j]
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.06:
				uniq = false
		if uniq:
			distinct += 1
	check(distinct >= 8, "outfit_colors_distinct:%d/10" % distinct)

	# 前后厚度差：前侧（胸/腹）必须比后侧（肩胛/臀/背沟）更凸，否则躯干是纸板
	# 注意：胸腹前凸现在直接并入躯干截面深度（不再有独立 pectoral 部件），
	# 所以这里取躯干层的前缘 vs 后缘。
	var front_z := 0.0
	var back_z := 0.0
	for prt in parts3:
		var d6: Dictionary = prt
		var slot6 := str(d6.get("slot", ""))
		var c6: Vector3 = d6.get("center", Vector3.ZERO)
		var s6: Vector3 = d6.get("size", Vector3.ZERO)
		if slot6 == "torso":
			front_z = maxf(front_z, c6.z + s6.z * 0.5)
			back_z = maxf(back_z, -(c6.z - s6.z * 0.5))
	check(front_z > back_z + 0.005, "torso_front_thicker:%.3f>%.3f" % [front_z, back_z])

	# 腿加粗：大腿中段直径必须明显大于髋关节间距以外的细杆（防止又退回牙签腿）
	var thigh_w := 0.0
	for prt in parts3:
		var d7: Dictionary = prt
		if str(d7.get("bone", "")) == "thigh_l":
			thigh_w = maxf(thigh_w, (d7.get("size", Vector3.ZERO) as Vector3).x)
	check(thigh_w >= 0.150, "thigh_thickness:%.3f" % thigh_w)

	# 结构连续性：相邻骨节的竖直区间必须重叠，不能出现"头浮在身体上"的缺口。
	# 判定用部件数据的 y 区间（渲染前的真值），阈值 0 容忍 0 缝隙。
	var spans: Dictionary = {}
	for prt in parts3:
		var d9: Dictionary = prt
		var b9 := str(d9.get("bone", ""))
		var c9: Vector3 = d9.get("center", Vector3.ZERO)
		var s9: Vector3 = d9.get("size", Vector3.ZERO)
		var lo9 := c9.y - s9.y * 0.5
		var hi9 := c9.y + s9.y * 0.5
		if not spans.has(b9):
			spans[b9] = [lo9, hi9]
		else:
			var cur: Array = spans[b9]
			cur[0] = minf(float(cur[0]), lo9)
			cur[1] = maxf(float(cur[1]), hi9)
	# 骨节链：hips → spine → chest → neck → head，thigh → shin → foot
	var chains := [["hips", "spine"], ["spine", "chest"], ["chest", "neck"],
		["neck", "head"], ["thigh_l", "shin_l"], ["shin_l", "foot_l"]]
	var gap_report := ""
	var all_overlap := true
	for pair in chains:
		var a := str(pair[0])
		var b := str(pair[1])
		if not spans.has(a) or not spans.has(b):
			all_overlap = false
			gap_report += "%s-missing " % a
			continue
		var top_a := float((spans[a] as Array)[1])
		var bot_b := float((spans[b] as Array)[0])
		# 允许 1mm 数值误差；超过就是真缺口
		if bot_b > top_a + 0.001:
			all_overlap = false
			gap_report += "%s→%s gap=%.3f " % [a, b, bot_b - top_a]
	check(all_overlap, "bone_chain_no_gaps %s" % gap_report)

	# 手臂与躯干必须横向重叠（不是两块分开的板）
	var torso_x := 0.0
	var arm_x_in := 9.0
	for prt in parts3:
		var da: Dictionary = prt
		var sa := str(da.get("slot", ""))
		var ca: Vector3 = da.get("center", Vector3.ZERO)
		var za: Vector3 = da.get("size", Vector3.ZERO)
		if sa in ["torso", "shoulder_yoke", "deltoid"]:
			torso_x = maxf(torso_x, ca.x + za.x * 0.5)
		if str(da.get("bone", "")).begins_with("upperarm") and ca.x > 0.0:
			arm_x_in = minf(arm_x_in, ca.x - za.x * 0.5)
	check(torso_x >= arm_x_in - 0.005,
		"arm_overlaps_torso:torso_edge=%.3f arm_inner=%.3f" % [torso_x, arm_x_in])

	# chunk 挂接自检（重写 _emit_chunk 后的回归护栏）：
	# 每个骨节的几何包围盒必须在"关节点附近"，而不是整块停在偏移位置上。
	var b2 = AV.new()
	builder = b2
	var canon: Dictionary = base_av.duplicate(true)
	canon["proportions"] = {"height_m": 1.72, "leg_h": 0.62, "arm_h": 0.57,
		"shoulder_mult": 1.0, "hip_mult": 1.0, "limb_mult": 1.0, "chest_mult": 1.0}
	b2.build_rig(canon, {"build": 1.0}, "idle", 0.024)
	var bounds: Dictionary = (b2.rig.last_bone_stats.get("chunk_bounds", {}) if b2.rig != null else {})
	check(not bounds.is_empty(), "chunk_bounds_recorded:%d" % bounds.size())
	var upper_ok := false
	if bounds.has("B_upperarm_l"):
		var bb: Dictionary = bounds["B_upperarm_l"]
		var hi_y: float = float((bb.get("hi", [0, 0, 0]) as Array)[1])
		# 上臂在骨节局部空间应当向下延伸（hi.y 接近 0），不是整块漂到 +0.3 以上
		upper_ok = hi_y < 0.06
	check(upper_ok, "upperarm_chunk_below_shoulder:hi_y=%.3f" % float(((bounds.get("B_upperarm_l", {}) as Dictionary).get("hi", [0,0,0]) as Array)[1]))
	var hip_ok := false
	if bounds.has("B_hips"):
		var hb: Dictionary = bounds["B_hips"]
		var hy: float = float((hb.get("hi", [0, 0, 0]) as Array)[1])
		hip_ok = hy < 0.25
	check(hip_ok, "hips_chunk_near_joint")
	print("AV SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("AV FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)
