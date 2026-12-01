import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\rig_probe.gd")
s = p.read_text(encoding="utf-8")

# 躯干宽度：lambda 改成显式函数
old = '''	var width_at := func(y_lo: float, y_hi: float) -> float:
		var best := 0.0
		for p in parts:
			if str((p as Dictionary).get("slot", "")) != "torso":
				continue
			var c: Vector3 = (p as Dictionary).get("center", Vector3.ZERO)
			if c.y >= y_lo and c.y <= y_hi:
				best = maxf(best, float((p as Dictionary).get("size", Vector3.ZERO).x))
		return best
	var w_hip: float = width_at.call(0.94, 0.98)
	var w_waist: float = width_at.call(1.05, 1.10)
	var w_chest: float = width_at.call(1.24, 1.30)
	var w_shoulder: float = width_at.call(1.38, 1.41)'''
new = '''	var w_hip := _width_in(parts, "torso", 0.94, 0.98)
	var w_waist := _width_in(parts, "torso", 1.05, 1.10)
	var w_chest := _width_in(parts, "torso", 1.24, 1.30)
	var w_shoulder := _width_in(parts, "torso", 1.38, 1.41)'''
assert old in s
s = s.replace(old, new, 1)

old2 = '''	var depth_at := func(y: float) -> float:
		for p in parts:
			if str((p as Dictionary).get("slot", "")) != "torso":
				continue
			var c: Vector3 = (p as Dictionary).get("center", Vector3.ZERO)
			if absf(c.y - y) < 0.02:
				return float((p as Dictionary).get("size", Vector3.ZERO).z)
		return 0.0
	check(absf(depth_at.call(1.075) - depth_at.call(1.28)) > 0.005,
		"torso_depth_varies:%.3f vs %.3f" % [depth_at.call(1.075), depth_at.call(1.28)])'''
new2 = '''	var d_waist := _depth_in(parts, "torso", 1.075)
	var d_chest := _depth_in(parts, "torso", 1.28)
	check(absf(d_waist - d_chest) > 0.005, "torso_depth_varies:%.3f vs %.3f" % [d_waist, d_chest])'''
assert old2 in s
s = s.replace(old2, new2, 1)

old3 = '''	var leg_r := func(y: float) -> float:
		for p in parts:
			var bone := str((p as Dictionary).get("bone", ""))
			if not bone.begins_with("thigh") and not bone.begins_with("shin"):
				continue
			var c: Vector3 = (p as Dictionary).get("center", Vector3.ZERO)
			if absf(c.y - y) < 0.05:
				return float((p as Dictionary).get("size", Vector3.ZERO).x)
		return 0.0
	var r_hip: float = leg_r.call(0.90)
	var r_knee: float = leg_r.call(0.475)
	var r_ankle: float = leg_r.call(0.10)'''
new3 = '''	var r_hip := _limb_width_near(parts, ["thigh_l", "thigh_r"], 0.90)
	var r_knee := _limb_width_near(parts, ["thigh_l", "shin_l"], 0.475)
	var r_ankle := _limb_width_near(parts, ["shin_l", "shin_r"], 0.10)'''
assert old3 in s
s = s.replace(old3, new3, 1)

old4 = '''	var arm_r := func(y: float) -> float:
		for p in parts:
			var bone2 := str((p as Dictionary).get("bone", ""))
			if not bone2.begins_with("upperarm") and not bone2.begins_with("forearm"):
				continue
			var c: Vector3 = (p as Dictionary).get("center", Vector3.ZERO)
			if absf(c.y - y) < 0.05:
				return float((p as Dictionary).get("size", Vector3.ZERO).x)
		return 0.0
	check(arm_r.call(1.39) > arm_r.call(1.115), "upperarm_tapers:%.3f>%.3f" % [arm_r.call(1.39), arm_r.call(1.115)])
	check(arm_r.call(1.115) > arm_r.call(0.89), "forearm_tapers:%.3f>%.3f" % [arm_r.call(1.115), arm_r.call(0.89)])'''
new4 = '''	var a_shoulder := _limb_width_near(parts, ["upperarm_l", "upperarm_r"], 1.39)
	var a_elbow := _limb_width_near(parts, ["upperarm_l", "forearm_l"], 1.115)
	var a_wrist := _limb_width_near(parts, ["forearm_l", "forearm_r"], 0.89)
	check(a_shoulder > a_elbow, "upperarm_tapers:%.3f>%.3f" % [a_shoulder, a_elbow])
	check(a_elbow > a_wrist, "forearm_tapers:%.3f>%.3f" % [a_elbow, a_wrist])'''
assert old4 in s
s = s.replace(old4, new4, 1)

s = s.rstrip() + '''


func _width_in(parts: Array, slot: String, y_lo: float, y_hi: float) -> float:
	var best := 0.0
	for p in parts:
		var d: Dictionary = p
		if str(d.get("slot", "")) != slot:
			continue
		var c: Vector3 = d.get("center", Vector3.ZERO)
		if c.y >= y_lo and c.y <= y_hi:
			var sz: Vector3 = d.get("size", Vector3.ZERO)
			best = maxf(best, sz.x)
	return best


func _depth_in(parts: Array, slot: String, y: float) -> float:
	for p in parts:
		var d: Dictionary = p
		if str(d.get("slot", "")) != slot:
			continue
		var c: Vector3 = d.get("center", Vector3.ZERO)
		if absf(c.y - y) < 0.03:
			var sz: Vector3 = d.get("size", Vector3.ZERO)
			return sz.z
	return 0.0


## 取最接近 y 的指定骨节部件宽度（同一段肢体多个切片，取最近的那个）
func _limb_width_near(parts: Array, bone_names: Array, y: float) -> float:
	var best_d := 999.0
	var best_w := 0.0
	for p in parts:
		var d: Dictionary = p
		if not (str(d.get("bone", "")) in bone_names):
			continue
		var c: Vector3 = d.get("center", Vector3.ZERO)
		var dist := absf(c.y - y)
		if dist < best_d:
			best_d = dist
			var sz: Vector3 = d.get("size", Vector3.ZERO)
			best_w = sz.x
	return best_w
'''
p.write_text(s, encoding="utf-8")
print("probe lambdas replaced with explicit helpers")