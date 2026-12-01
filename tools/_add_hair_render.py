from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\voxel_avatar.gd")
src = p.read_text(encoding="utf-8")

# 1) build() 里调用 _build_hair
old = '''	_build_head(avatar, head_center_y)
	_build_accessory(avatar, leg_top, torso_h, leg_top + torso_h)'''
new = '''	_build_head(avatar, head_center_y)
	_build_hair(avatar, head_center_y, head_size)
	_build_accessory(avatar, leg_top, torso_h, leg_top + torso_h)'''
if old in src:
    src = src.replace(old, new, 1)
    print("build order patched")
else:
    print("ANCHOR A NOT FOUND")

# 2) 加 _build_hair 与 _body_mult
fn = '''

## 头发：14 种发型按 shape 生成不同体素结构。
## 这是独立槽位，与头型解耦：同一个人可以方头+马尾。
func _build_hair(avatar: Dictionary, head_center_y: float, head_size: Array) -> void:
	var hair: Dictionary = avatar.get("hair", {})
	if hair.is_empty():
		return
	var shape := str(hair.get("shape", "cap"))
	var hw: float = float(head_size[0])
	var hh: float = float(head_size[1])
	var hd: float = float(head_size[2])
	var length: float = float(hair.get("length", 0.08))
	var volume: float = float(hair.get("volume", 0.08))
	var color: Color = _hair_color(avatar)
	var top_y := head_center_y + hh * 0.5
	var back_z := -hd * 0.5

	# 头顶基础层：所有发型都有
	_add_box(Vector3(0.0, top_y - 0.012, 0.0),
		Vector3(hw + volume * 2.0, 0.035 + volume, hd + volume * 2.0), color)

	match shape:
		"cap":
			# 贴头皮
			_add_box(Vector3(0.0, top_y - 0.04, 0.0),
				Vector3(hw + volume * 1.6, 0.05, hd + volume * 1.6), color.darkened(0.05))
		"split":
			# 分头：两侧各一片
			for sx in [-1.0, 1.0]:
				_add_box(Vector3(sx * hw * 0.28, top_y - 0.03, 0.0),
					Vector3(hw * 0.46, 0.06, hd + volume), color)
			_add_box(Vector3(0.0, top_y - 0.055, hd * 0.30),
				Vector3(0.012, 0.05, hd * 0.55), color.darkened(0.18))
		"bowl":
			# 盖碗：四周下垂盖耳
			_add_box(Vector3(0.0, top_y - 0.07, 0.0),
				Vector3(hw + volume * 2.2, 0.10, hd + volume * 2.2), color)
			for sx in [-1.0, 1.0]:
				_add_box(Vector3(sx * (hw * 0.5 + 0.02), head_center_y + hh * 0.10, 0.0),
					Vector3(0.035, hh * 0.55, hd * 0.9), color.darkened(0.06))
		"drape":
			# 长直：头顶 + 两侧长片 + 背后长片
			for sx in [-1.0, 1.0]:
				_add_box(Vector3(sx * (hw * 0.5 + 0.025), head_center_y - length * 0.28, 0.0),
					Vector3(0.05, length, hd * 0.95), color)
			_add_box(Vector3(0.0, head_center_y - length * 0.32, back_z - 0.03),
				Vector3(hw * 0.98, length, 0.05), color.darkened(0.05))
		"drape_wave":
			# 长卷：长片分 3 段，每段稍微错位形成波浪
			for sx in [-1.0, 1.0]:
				for seg in range(3):
					var y := head_center_y - length * (0.12 + 0.28 * float(seg))
					var off := 0.02 if seg % 2 == 0 else -0.02
					_add_box(Vector3(sx * (hw * 0.5 + 0.025 + off), y, 0.0),
						Vector3(0.06 + volume * 0.3, length / 3.4, hd * 0.95), color)
			_add_box(Vector3(0.0, head_center_y - length * 0.34, back_z - 0.035),
				Vector3(hw * 1.0, length * 0.9, 0.06), color.darkened(0.06))
		"tail_back":
			# 马尾：头顶 + 后方束起
			_add_box(Vector3(0.0, top_y - 0.03, back_z - 0.02),
				Vector3(hw * 0.55, 0.06, 0.06), color)
			_add_box(Vector3(0.0, head_center_y - length * 0.22, back_z - 0.11),
				Vector3(0.10, length, 0.10), color)
		"bun":
			# 发髻：头顶后方一个球
			_add_box(Vector3(0.0, top_y + 0.02, back_z - 0.02),
				Vector3(hw * 0.62, 0.12, hd * 0.55), color)
			_add_box(Vector3(0.0, top_y + 0.09, back_z - 0.02),
				Vector3(hw * 0.45, 0.06, hd * 0.40), color.lightened(0.04))
		"braid":
			# 辫子：后方分 4 节，逐节变细
			for seg in range(4):
				var y := head_center_y - length * (0.10 + 0.22 * float(seg))
				var w := 0.10 - float(seg) * 0.012
				_add_box(Vector3(0.0, y, back_z - 0.08),
					Vector3(w, length / 5.0, w), color.darkened(0.04 * float(seg)))
		"curly":
			# 卷毛：多个小块堆在头顶与两侧
			for i in range(10):
				var a := TAU * float(i) / 10.0
				_add_box(Vector3(sin(a) * hw * 0.52, top_y - 0.02 + cos(a * 2.0) * 0.03,
					cos(a) * hd * 0.52),
					Vector3(0.09, 0.09, 0.09), color)
		"hood":
			# 兜帽：整个头包住，只留脸
			_add_box(Vector3(0.0, head_center_y + 0.02, back_z - 0.05),
				Vector3(hw + 0.10, hh + 0.14, hd + 0.10), color.darkened(0.10))
			_add_box(Vector3(0.0, head_center_y + hh * 0.32, hd * 0.46),
				Vector3(hw * 1.02, hh * 0.34, 0.06), color.darkened(0.16))
		"undercut":
			# 两侧剃：顶部厚，两侧薄
			_add_box(Vector3(0.0, top_y - 0.02, 0.0),
				Vector3(hw + volume * 2.6, 0.10, hd + volume * 2.0), color)
			for sx in [-1.0, 1.0]:
				_add_box(Vector3(sx * (hw * 0.5 + 0.008), head_center_y + hh * 0.18, 0.0),
					Vector3(0.018, hh * 0.35, hd * 0.85), color.darkened(0.28))
		"tail_low":
			# 低束：颈后一束
			_add_box(Vector3(0.0, head_center_y - hh * 0.42, back_z - 0.07),
				Vector3(0.11, length, 0.09), color)
	return

func _hair_color(avatar: Dictionary) -> Color:
	var hc: Dictionary = avatar.get("hair_color", {})
	var shade := str(hc.get("shade", "#2b2926"))
	return Color(shade) if shade.begins_with("#") else Color("2b2926")

## 体型倍率：肩宽/髂宽/胸廓/肢体粗细各自独立
func _body_mult(avatar: Dictionary, key: String) -> float:
	var pd: Dictionary = avatar.get("proportions", {})
	match key:
		"shoulder": return float(pd.get("shoulder_mult", 1.0))
		"hip": return float(pd.get("hip_mult", 1.0))
		"chest": return float(pd.get("chest_mult", 1.0))
		"limb": return float(pd.get("limb_mult", 1.0))
	return 1.0
'''
# 插到 _build_torso 之前
anchor = "## 躯干：主体 + 衣物加厚"
if anchor in src:
    src = src.replace(anchor, fn + "\n" + anchor, 1)
    print("hair function inserted")
else:
    print("ANCHOR B NOT FOUND")

p.write_text(src, encoding="utf-8")
print("done")
