import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\voxel_avatar.gd")
s = p.read_text(encoding="utf-8")
orig = len(s)

# ── 5. 腿部：加膝/踝关节带与袖口（细档位才可见）──
old = '''		# 脚
		_add_box(Vector3(x, foot_y + 0.04, 0.03),
			Vector3(0.13, 0.08, 0.22), PALETTE.belt)'''
new = '''		# 脚
		_add_box(Vector3(x, foot_y + 0.04, 0.03),
			Vector3(0.13, 0.08, 0.22), PALETTE.belt)
		# 关节与衣褶：细档位才读得出来，粗档位会被栅格吞掉，属于"有更好"而非"必须有"
		if cell_size <= 0.05:
			var knee_y := foot_y + lower_h
			_add_box(Vector3(x, knee_y, 0.0),
				Vector3(float(upper_size[0]) * limb_m * 0.96, 0.030, float(upper_size[2]) * limb_m * 0.96),
				cloth_color.darkened(0.14))
			_add_box(Vector3(x, foot_y + 0.10, 0.0),
				Vector3(float(lower_size[0]) * 0.92, 0.028, float(lower_size[2]) * 0.92),
				PALETTE.belt)
			# 裤脚褶：一条横向浅色带
			_add_box(Vector3(x, foot_y + lower_h * 0.32, 0.0),
				Vector3(float(lower_size[0]) * limb_m * 1.04, 0.022, float(lower_size[2]) * limb_m * 1.04),
				cloth_color.lightened(0.06))'''
assert old in s
s = s.replace(old, new, 1)

# ── 6. 手臂：加肘带、袖口、手分拇指 ──
old2 = '''		# 手
		var hand_y: float = shoulder_y - upper_h * 0.5 - lower_h - 0.035
		_add_box(Vector3(fore_x, hand_y, 0.0),
			Vector3(0.085, 0.075, 0.085), PALETTE.skin)'''
new2 = '''		# 手
		var hand_y: float = shoulder_y - upper_h * 0.5 - lower_h - 0.035
		var skin_hand := _skin(avatar)
		_add_box(Vector3(fore_x, hand_y, 0.0),
			Vector3(0.085, 0.075, 0.085), skin_hand)
		if cell_size <= 0.05:
			# 拇指：一个偏侧的小块，让手不再是一个方疙瘩
			_add_box(Vector3(fore_x - side * 0.050, hand_y - 0.004, 0.020),
				Vector3(0.034, 0.052, 0.040), skin_hand.darkened(0.05))
			# 肘带
			var elbow_y: float = shoulder_y - upper_h * 0.5
			_add_box(Vector3(x, elbow_y, 0.0),
				Vector3(float(upper_size[0]) * limb_arm * 0.94, 0.028, float(upper_size[2]) * limb_arm * 0.94),
				color.darkened(0.15))
			# 袖口
			_add_box(Vector3(fore_x, shoulder_y - upper_h * 0.5 - lower_h + 0.014, 0.0),
				Vector3(float(lower_size[0]) * 1.18, 0.030, float(lower_size[2]) * 1.18),
				color.lightened(0.08))'''
assert old2 in s
s = s.replace(old2, new2, 1)

# ── 7. 躯干：领口、衣缝、以及病态时的绷带 ──
old3 = '''	# 围裙 / 叠穿的下摆
	if str(cloth.get("id", "")) in ["cloth_apron", "cloth_layered", "cloth_coat_long"]:'''
new3 = '''	# 领口与衣缝：细档位读得出来
	if cell_size <= 0.05:
		var neck_y: float = leg_top + torso_h - 0.012
		_add_box(Vector3(0.0, neck_y, 0.0),
			Vector3(float(size[0]) * 0.56, 0.026, float(size[2]) * 0.56), color.darkened(0.22))
		# 前襟竖缝
		_add_box(Vector3(0.0, leg_top + torso_h * 0.52, body_d * 0.5 - 0.006),
			Vector3(0.016, torso_h * 0.62, 0.014), color.darkened(0.20))
		# 腰带
		_add_box(Vector3(0.0, leg_top + 0.030, 0.0),
			Vector3(body_w * 1.02, 0.034, body_d * 1.02), PALETTE.belt)
	# 身体状况的可见标记：受伤 → 绷带；病 → 手臂内侧的敷料
	if bool(body.get("injured", false)):
		_add_box(Vector3(0.0, leg_top + torso_h * 0.62, body_d * 0.5 - 0.004),
			Vector3(body_w * 0.72, 0.070, 0.016), PALETTE.gauze)
	if bool(body.get("sick", false)) and cell_size <= 0.05:
		_add_box(Vector3(-body_w * 0.34, leg_top + torso_h * 0.30, body_d * 0.5 - 0.004),
			Vector3(body_w * 0.22, 0.052, 0.014), PALETTE.gauze.darkened(0.08))
	# 围裙 / 叠穿的下摆
	if str(cloth.get("id", "")) in ["cloth_apron", "cloth_layered", "cloth_coat_long"]:'''
assert old3 in s
s = s.replace(old3, new3, 1)

# ── 8. 体态随身体状况改变 ──
old4 = '''func _apply_posture_voxel(avatar: Dictionary, node: Node3D) -> void:
	if node == null:
		return
	var posture: Dictionary = avatar.get("posture", {})
	var lean: float = float(posture.get("lean", 0.0)) + float((avatar.get("torso", {}) as Dictionary).get("lean", 0.0))
	var weight_shift: float = float(posture.get("weight_shift", 0.0))
	if absf(lean) > 0.001:
		node.rotation.x = -lean
	if absf(weight_shift) > 0.001:
		node.position.x = weight_shift'''
new4 = '''## 体态：基础姿态 + 身体状况。
## 疲劳会塌肩前倾，生病会额外歪一点，愤怒会挺直。
## 这一步没有动画，只有"当前状态的定格"，但足以让人一眼看出谁快撑不住了。
func _apply_posture_voxel(avatar: Dictionary, node: Node3D) -> void:
	if node == null:
		return
	var posture: Dictionary = avatar.get("posture", {})
	var lean: float = float(posture.get("lean", 0.0)) + float((avatar.get("torso", {}) as Dictionary).get("lean", 0.0))
	var weight_shift: float = float(posture.get("weight_shift", 0.0))

	var fatigue := clampf(float(body.get("fatigue", 0)) / 100.0, 0.0, 1.0)
	var anger := clampf(float(body.get("anger", 20)) / 100.0, 0.0, 1.0)
	var sick := 1.0 if bool(body.get("sick", false)) else 0.0
	# 疲劳/病态前倾，愤怒挺直
	lean += fatigue * 0.10 + sick * 0.05 - anger * 0.04
	weight_shift += (fatigue * 0.035) * (1.0 if fmod(float(body.get("fatigue", 0)), 2.0) < 1.0 else -1.0)

	if absf(lean) > 0.001:
		node.rotation.x = -lean
	if absf(weight_shift) > 0.001:
		node.position.x = weight_shift
	# 下沉：疲劳时整体略低，视觉上"塌下去"
	var sink := fatigue * 0.045 + sick * 0.02
	if sink > 0.001:
		node.position.y = -sink'''
assert old4 in s
s = s.replace(old4, new4, 1)

p.write_text(s, encoding="utf-8")
print("body detail patched, delta:", len(s) - orig)