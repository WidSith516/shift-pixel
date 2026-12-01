import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\voxel_avatar.gd")
s = p.read_text(encoding="utf-8")
orig = len(s)

# ── 1. 常量：细分级 + 面部风格 ──
old = '''const BODY = preload("res://voxel_body.gd")
const DETAIL_DEFAULT := "voxel"
const CELL_DEFAULT := 0.06'''
new = '''const BODY = preload("res://voxel_body.gd")
const DETAIL_DEFAULT := "voxel"

## 体素格尺寸分档。
##   closeup 0.030 —— 捏人预览/特写：能读出眉骨、嘴线、手指、袖口
##   game    0.045 —— 场景内：仍是体素，但格数减半
##   far     0.060 —— 远景 LOD：只剩剪影
## 之前统一 0.06，导致"再细一点"无从下手——现在把档位显式化。
const CELL_PRESETS := {"closeup": 0.030, "game": 0.045, "far": 0.060}
const CELL_DEFAULT := 0.045

## 面部风格：
##   "plain" —— 简化结构（眉骨/眼带/鼻/嘴线），无表情。默认。
##   "blank" —— 完全无五官，只有头型与遮挡件（旧行为）。
const FACE_DEFAULT := "plain"'''
assert old in s
s = s.replace(old, new, 1)

# ── 2. 成员：身体状况 + 面部风格 ──
old2 = '''var detail: String = DETAIL_DEFAULT
var cell_size: float = CELL_DEFAULT
var last_stats: Dictionary = {}'''
new2 = '''var detail: String = DETAIL_DEFAULT
var cell_size: float = CELL_DEFAULT
var last_stats: Dictionary = {}
## 身体状况：影响体色、体态与临时包扎。
## 键：fatigue 0-100 / wellness -50-100 / sick bool / injured bool / anger 0-100
var body: Dictionary = {}
var face_style: String = FACE_DEFAULT
## 上一帧的体素签名，供"身体变化"对比用
var signature: String = ""'''
assert old2 in s
s = s.replace(old2, new2, 1)

# ── 3. build 接受 body_state 与 detail 档位 ──
old3 = '''func build(avatar: Dictionary, mode: String = "") -> void:
	if _parts_root == null:
		_ready()
	detail = mode if mode != "" else DETAIL_DEFAULT
	for child in _parts_root.get_children():
		child.queue_free()
'''
new3 = '''func build(avatar: Dictionary, mode: String = "", body_state: Dictionary = {}) -> void:
	if _parts_root == null:
		_ready()
	detail = mode if mode != "" else DETAIL_DEFAULT
	cell_size = float(CELL_PRESETS.get(detail, CELL_DEFAULT))
	body = body_state if body_state is Dictionary else {}
	face_style = str(avatar.get("face_style", FACE_DEFAULT))
	for child in _parts_root.get_children():
		child.queue_free()
'''
assert old3 in s
s = s.replace(old3, new3, 1)

# ── 4. 头部：简化面部结构 ──
old4 = '''func _build_head(avatar: Dictionary, center_y: float) -> void:
	var head: Dictionary = avatar.get("head", {})
	var size: Array = head.get("size", [0.42, 0.44, 0.42])
	var skin_tone: Color = PALETTE.skin if str(head.get("shade", "")).ends_with("a") else PALETTE.skin_alt
	_add_box(Vector3(0.0, center_y, 0.0),
		Vector3(float(size[0]), float(size[1]), float(size[2])), skin_tone)
	# 颈
	_add_box(Vector3(0.0, center_y - float(size[1]) * 0.5 - 0.04, 0.0),
		Vector3(0.13, 0.09, 0.13), skin_tone.darkened(0.08))
'''
new4 = '''## 肤色：基础色 × 身体状况。
## 疲劳/病态会让肤色去饱和、偏灰；暴怒会偏红。这是"身体情况"最便宜也最有效的读法。
func _skin(avatar: Dictionary, darken: float = 0.0) -> Color:
	var head: Dictionary = avatar.get("head", {})
	var base: Color = PALETTE.skin if str(head.get("shade", "")).ends_with("a") else PALETTE.skin_alt
	var fatigue := clampf(float(body.get("fatigue", 0)) / 100.0, 0.0, 1.0)
	var sick := bool(body.get("sick", false))
	var wellness := float(body.get("wellness", 100))
	var anger := clampf(float(body.get("anger", 20)) / 100.0, 0.0, 1.0)
	var c := base
	# 去饱和 → 变灰（疲劳/低健康）
	var pale := clampf(fatigue * 0.45 + (1.0 - clampf((wellness + 50.0) / 150.0, 0.0, 1.0)) * 0.45, 0.0, 0.8)
	if sick:
		pale = clampf(pale + 0.15, 0.0, 0.85)
	var lum := c.get_luminance()
	c = c.lerp(Color(lum, lum, lum), pale)
	# 暴怒 → 偏红
	c = c.lerp(Color(0.62, 0.34, 0.32), anger * 0.18)
	if darken > 0.0:
		c = c.darkened(darken)
	return c

func _build_head(avatar: Dictionary, center_y: float) -> void:
	var head: Dictionary = avatar.get("head", {})
	var size: Array = head.get("size", [0.42, 0.44, 0.42])
	var skin_tone: Color = _skin(avatar)
	_add_box(Vector3(0.0, center_y, 0.0),
		Vector3(float(size[0]), float(size[1]), float(size[2])), skin_tone)
	# 颈
	_add_box(Vector3(0.0, center_y - float(size[1]) * 0.5 - 0.04, 0.0),
		Vector3(0.13, 0.09, 0.13), skin_tone.darkened(0.08))
	# 简化面部结构：给"是人"的读法，但不给表情。
	# 只有 closeup/game 档位才加——far 档位加了也会被栅格吞掉。
	if face_style == "plain" and cell_size <= 0.05:
		var hw := float(size[0])
		var hh := float(size[1])
		var hd := float(size[2])
		var face_z := hd * 0.5
		var brow := skin_tone.darkened(0.16)
		var socket := skin_tone.darkened(0.30)
		var line := skin_tone.darkened(0.42)
		# 眉骨：一条横棱
		_add_box(Vector3(0.0, center_y + hh * 0.20, face_z - 0.012),
			Vector3(hw * 0.86, 0.030, 0.028), brow)
		# 眼窝带：横贯的凹槽（不是眼睛，是一条阴影）
		_add_box(Vector3(0.0, center_y + hh * 0.10, face_z - 0.016),
			Vector3(hw * 0.78, 0.034, 0.020), socket)
		# 鼻梁：一个窄凸块
		_add_box(Vector3(0.0, center_y - hh * 0.02, face_z + 0.006),
			Vector3(0.052, hh * 0.20, 0.030), skin_tone.lightened(0.04))
		# 嘴线：极窄一条，没有形状（不构成表情）
		_add_box(Vector3(0.0, center_y - hh * 0.26, face_z - 0.010),
			Vector3(hw * 0.30, 0.014, 0.018), line)
		# 下颌收窄
		_add_box(Vector3(0.0, center_y - hh * 0.46, 0.0),
			Vector3(hw * 0.72, 0.045, hd * 0.72), skin_tone.darkened(0.06))
'''
assert old4 in s
s = s.replace(old4, new4, 1)

p.write_text(s, encoding="utf-8")
print("head + constants patched, delta:", len(s) - orig)