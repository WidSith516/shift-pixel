extends SceneTree
## 逐骨节打印世界包围盒（关节 + 局部包围盒），量化装配间隙。

const AV = preload("res://voxel_avatar.gd")
const SHAPE = preload("res://body_shape.gd")

func _initialize() -> void:
	var av := {"id": "diag_body", "sex": "neutral", "build": 1.0,
		"culture": "zh_mainland", "age_ratio": 0.30, "build_type": "slouched",
		"hair": {"id": "hair_crop"}, "hair_color": {"id": "c", "color": "3a2a1e"},
		"hair_highlight": "none",
		"clothing": {"id": "cloth_vest", "thickness": 0.03, "sleeves": false},
		"proportions": {"height_m": 1.72, "torso_h": 0.58, "leg_h": 0.62, "arm_h": 0.57,
			"leg_ratio": 0.38, "shoulder_mult": 1.0, "hip_mult": 1.0,
			"limb_mult": 1.0, "chest_mult": 1.0, "build": 1.0}}
	var a = AV.new()
	get_root().add_child(a)
	a.build_rig(av, {"fatigue": 20, "wellness": 78}, "idle", 0.026)
	await process_frame
	await process_frame
	var bounds: Dictionary = a.rig.last_bone_stats.get("chunk_bounds", {})
	var spec: Dictionary = a.rig.spec
	var keys: Array = bounds.keys()
	keys.sort()
	for k in keys:
		var bare := str(k).replace("B_", "").replace("_hair", "")
		if not spec.has(bare):
			continue
		var b: Dictionary = bounds[k]
		var joint: Vector3 = (spec[bare] as Dictionary).get("joint", Vector3.ZERO)
		var lo: Array = b.lo
		var hi: Array = b.hi
		print("D %-12s y=%.3f..%.3f x=%.3f..%.3f joint=%.3f"
			% [bare, joint.y + float(lo[1]), joint.y + float(hi[1]),
				joint.x + float(lo[0]), joint.x + float(hi[0]), joint.y])
	# 也打印部件级数据（真实安装依据）
	var pal := {"skin": Color(0.78, 0.65, 0.55), "hair": Color(0.4, 0.4, 0.4),
		"cloth": Color(0.3, 0.34, 0.3), "trouser": Color(0.25, 0.27, 0.28),
		"shoe": Color(0.12, 0.12, 0.13), "trim": Color(0.6, 0.5, 0.3)}
	var parts: Array = SHAPE.build_person(av, {"build": 1.0, "sex": "neutral"}, pal)
	var byslot := {}
	for p in parts:
		var d: Dictionary = p
		var sl := str(d.get("slot", ""))
		var c: Vector3 = d.get("center", Vector3.ZERO)
		var sz: Vector3 = d.get("size", Vector3.ZERO)
		if not byslot.has(sl):
			byslot[sl] = [c.y - sz.y * 0.5, c.y + sz.y * 0.5, absf(c.x) + sz.x * 0.5]
		else:
			var e: Array = byslot[sl]
			e[0] = minf(float(e[0]), c.y - sz.y * 0.5)
			e[1] = maxf(float(e[1]), c.y + sz.y * 0.5)
			e[2] = maxf(float(e[2]), absf(c.x) + sz.x * 0.5)
	for sl in ["neck", "neck_base", "shoulder_yoke", "torso", "head", "jaw",
			"outfit", "collar", "deltoid"]:
		if byslot.has(sl):
			var e2: Array = byslot[sl]
			print("S %-14s y=%.3f..%.3f halfX=%.3f" % [sl, e2[0], e2[1], e2[2]])
	for k2 in ["upperarm_l", "forearm_l"]:
		var lo2 := 9.0
		var hi2 := -9.0
		var hx := 0.0
		for p in parts:
			var d2: Dictionary = p
			if str(d2.get("bone", "")) != k2:
				continue
			var c2: Vector3 = d2.get("center", Vector3.ZERO)
			var s2: Vector3 = d2.get("size", Vector3.ZERO)
			lo2 = minf(lo2, c2.y - s2.y * 0.5)
			hi2 = maxf(hi2, c2.y + s2.y * 0.5)
			hx = maxf(hx, absf(c2.x) + s2.x * 0.5)
		print("S %-14s y=%.3f..%.3f halfX=%.3f" % [k2, lo2, hi2, hx])
	quit(0)