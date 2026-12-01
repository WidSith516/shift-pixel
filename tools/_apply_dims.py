from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\voxel_avatar.gd")
src = p.read_text(encoding="utf-8")

# 躯干：宽度用 shoulder，深度用 chest
old = '''	var body_w: float = float(size[0]) + thickness * 2.0 + oversized
	var body_d: float = float(size[2]) + thickness * 2.0 + oversized'''
new = '''	# 体型：肩宽影响横向，胸廓影响纵深
	var sw := _body_mult(avatar, "shoulder")
	var cd := _body_mult(avatar, "chest")
	var body_w: float = (float(size[0]) + thickness * 2.0 + oversized) * sw
	var body_d: float = (float(size[2]) + thickness * 2.0 + oversized) * cd'''
if old in src:
    src = src.replace(old, new, 1)
    print("torso patched")
else:
    print("A NOT FOUND")

# 腿：粗细用 limb，髋距用 hip
old2 = '''	var stance: float = float(legs.get("stance", 0.0))
	var hip_offset: float = 0.11 + stance'''
new2 = '''	var stance: float = float(legs.get("stance", 0.0))
	# 髂宽影响两腿间距，肢体粗细影响腿围
	var hip_m := _body_mult(avatar, "hip")
	var limb_m := _body_mult(avatar, "limb")
	var hip_offset: float = (0.11 + stance) * hip_m'''
if old2 in src:
    src = src.replace(old2, new2, 1)
    print("legs offset patched")
else:
    print("B NOT FOUND")

old3 = '''		_add_box(Vector3(x, foot_y + lower_h + upper_h * 0.5, 0.0),
			Vector3(upper_size[0], upper_h, upper_size[2]), cloth_color)
		# 小腿
		_add_box(Vector3(x, foot_y + lower_h * 0.5, 0.0),
			Vector3(lower_size[0], lower_h, lower_size[2]), cloth_color.darkened(0.08))'''
new3 = '''		_add_box(Vector3(x, foot_y + lower_h + upper_h * 0.5, 0.0),
			Vector3(float(upper_size[0]) * limb_m, upper_h, float(upper_size[2]) * limb_m), cloth_color)
		# 小腿
		_add_box(Vector3(x, foot_y + lower_h * 0.5, 0.0),
			Vector3(float(lower_size[0]) * limb_m, lower_h, float(lower_size[2]) * limb_m), cloth_color.darkened(0.08))'''
if old3 in src:
    src = src.replace(old3, new3, 1)
    print("legs size patched")
else:
    print("C NOT FOUND")

# 手臂：粗细用 limb
old4 = '''	var shoulder_x: float = float(torso_size[0]) * 0.5 + float(upper_size[0]) * 0.5 + 0.01'''
new4 = '''	var limb_arm := _body_mult(avatar, "limb")
	var shoulder_x: float = (float(torso_size[0]) * 0.5 + float(upper_size[0]) * 0.5 + 0.01) * _body_mult(avatar, "shoulder")'''
if old4 in src:
    src = src.replace(old4, new4, 1)
    print("arms shoulder patched")
else:
    print("D NOT FOUND")

old5 = '''		_add_box(Vector3(x, shoulder_y, 0.0),
			Vector3(upper_size[0], upper_h, upper_size[2]), color)'''
new5 = '''		_add_box(Vector3(x, shoulder_y, 0.0),
			Vector3(float(upper_size[0]) * limb_arm, upper_h, float(upper_size[2]) * limb_arm), color)'''
if old5 in src:
    src = src.replace(old5, new5, 1)
    print("arms upper patched")
else:
    print("E NOT FOUND")

p.write_text(src, encoding="utf-8")
print("done")
