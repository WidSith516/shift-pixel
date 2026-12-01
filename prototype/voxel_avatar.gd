extends Node3D
## 体素角色拼装器：把 resident_factory 生成的分块外观数据拼成实体。
##
## 设计依据（用户已确认）：
##  - 全身分块：头/躯干/四肢/姿态/衣物/配件各自独立
##  - 去脸谱化：没有眼睛、嘴、表情
##  - 去年龄化：没有皱纹、发色、皮肤老化
##  - 面部遮挡件（面罩/围巾/护目片/纱布）是重要读法：遮挡越多，越难被读
##
## 用法：
##   var builder = VoxelAvatar.new()
##   add_child(builder)
##   builder.build(resident_avatar_dict)

const VOXEL := 0.08  # 体素边长（米）；1.7m 高 ≈ 21 格

## 细化管线：把同一份部件盒栅格化成真体素格，再用建筑那套 bevel+MultiMesh 输出。
## "coarse" = 旧的大盒子（每部件一个 BoxMesh）
## "voxel"  = 细体素格（默认，与建筑同一套表面语言）
## "auto"   = 格数可控时用 voxel，否则退回 coarse
const BODY = preload("res://voxel_body.gd")
const SHAPE = preload("res://body_shape.gd")
const RIG = preload("res://voxel_rig.gd")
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
const FACE_DEFAULT := "plain"

var _parts_root: Node3D
var _mesh_cache: Dictionary = {}
## 收集模式：只记录部件盒，不实例化节点。供体素管线复用同一份几何定义。
var collect := false
var collected: Array = []
var detail: String = DETAIL_DEFAULT
var cell_size: float = CELL_DEFAULT
var last_stats: Dictionary = {}
## 身体状况：影响体色、体态与临时包扎。
## 键：fatigue 0-100 / wellness -50-100 / sick bool / injured bool / anger 0-100
var body: Dictionary = {}
var face_style: String = FACE_DEFAULT
## 上一帧的体素签名，供"身体变化"对比用
var signature: String = ""
## 骨骼实例（build_rig 后有效）。它自己管动作，本节点只负责每帧驱动。
var rig = null

## 与灰盒一致的配色，避免角色和建筑打架
const PALETTE := {
	"skin": Color("95897c"),
	"skin_alt": Color("9c9083"),
	"cloth_dark": Color("4d5d63"),
	"cloth_mid": Color("5f6f68"),
	"cloth_light": Color("6b6155"),
	"cloth_worn": Color("575f58"),
	"metal": Color("8b9799"),
	"mask": Color("c9cfc0"),
	"gauze": Color("d8d5c4"),
	"visor": Color("7290a0"),
	"bag": Color("5a5548"),
	"belt": Color("4a5350"),
	"paper": Color("c8c4ae"),
	"cup": Color("98a49c"),
}

func _ready() -> void:
	if _parts_root == null:
		_parts_root = Node3D.new()
		_parts_root.name = "Parts"
		add_child(_parts_root)

## 主入口：根据 avatar 字典拼出整个人
## mode: "voxel"（默认，细体素）/ "coarse"（旧大盒子）/ "auto"
func build(avatar: Dictionary, mode: String = "", body_state: Dictionary = {}) -> void:
	if _parts_root == null:
		_ready()
	detail = mode if mode != "" else DETAIL_DEFAULT
	cell_size = float(CELL_PRESETS.get(detail, CELL_DEFAULT))
	body = body_state if body_state is Dictionary else {}
	face_style = str(avatar.get("face_style", FACE_DEFAULT))
	for child in _parts_root.get_children():
		# 立即释放：queue_free 延迟，重建时上一具身体会多活几帧，
		# 连续切人时两具身体叠在一起（角色看着越来越畸形的元凶之一）
		_parts_root.remove_child(child)
		child.free()

	# 细体素模式：先收集部件盒 → 栅格化 → 一次 MultiMesh 输出。
	# 失败或格数失控时自动退回 coarse，保证任何角色都画得出来。
	# "voxel"/"auto" 与三档 preset 名都走体素路径；只有显式 "coarse" 才退回大盒子。
	if detail == "voxel" or detail == "auto" or CELL_PRESETS.has(detail):
		if _build_voxel(avatar):
			return
		detail = "coarse"

	var proportions: Dictionary = avatar.get("proportions", {})
	var torso_h: float = float(proportions.get("torso_h", 0.58))
	var leg_h: float = float(proportions.get("leg_h", 0.62))
	var head_size: Array = (avatar.get("head", {}) as Dictionary).get("size", [0.42, 0.44, 0.42])

	var foot_y := 0.0
	var leg_top := foot_y + leg_h
	var torso_center_y := leg_top + torso_h * 0.5
	var head_center_y := leg_top + torso_h + float(head_size[1]) * 0.5 + 0.02

	_build_legs(avatar, foot_y, leg_h)
	_build_torso(avatar, leg_top, torso_h)
	_build_arms(avatar, leg_top, torso_h)
	_build_head(avatar, head_center_y)
	_build_hair(avatar, head_center_y, head_size)
	_build_accessory(avatar, leg_top, torso_h, leg_top + torso_h)
	_apply_posture(avatar, torso_center_y)

## 腿：左右两条，每条上下两段
## 用解剖比例 + 骨骼重建角色。
## 与 build() 的区别：build() 是"部件盒"，出来仍偏方条；
## build_rig() 走 body_shape 的截面轮廓，并有真实骨节可以动。
## 注意：每骨节栅格化（rig 几何）目前存在挂接偏移缺陷，可见渲染默认走盒体路径；
## 骨架数据仍保留，修好后把 USE_RIG_GEOMETRY 打开即可切回。
const USE_RIG_GEOMETRY := true
## 用现成的部件列表直接烘体素（分件拆解图/型表用）。
## 骨骼用默认比例，所以各分件位置与正常角色一致。
func build_parts(parts: Array, cell: float = 0.020) -> void:
	for ch in get_children():
		remove_child(ch)
		ch.free()
	_parts_root = Node3D.new()
	_parts_root.name = "Parts"
	add_child(_parts_root)
	rig = RIG.new()
	rig.build(_parts_root, parts, cell, {}, SHAPE.rig_spec())


func build_rig(avatar: Dictionary, body_state: Dictionary = {}, state: String = "idle", cell: float = 0.035) -> void:
	if _parts_root == null:
		_ready()
	for child in _parts_root.get_children():
		# 立即释放：queue_free 延迟，重建时上一具身体会多活几帧，
		# 连续切人时两具身体叠在一起（角色看着越来越畸形的元凶之一）
		_parts_root.remove_child(child)
		child.free()
	body = (body_state if body_state is Dictionary else {}).duplicate()
	# 体态/性别来自角色本身：调用方只传疲劳/病态是不够的，
	# 肥瘦与男女必须落在同一个 avatar 数据里，否则所有人都是一个体型。
	var props: Dictionary = avatar.get("proportions", {})
	if not body.has("build"):
		body["build"] = float(avatar.get("build", props.get("build", 1.0)))
	if not body.has("sex"):
		body["sex"] = str(avatar.get("sex", "neutral"))
	face_style = str(avatar.get("face_style", FACE_DEFAULT))
	detail = "rig"
	cell_size = cell
	var palette := {
		"skin": _skin(avatar),
		"cloth": _cloth_color(avatar),
		"trouser": _cloth_color(avatar).darkened(0.28),
		"shoe": PALETTE.belt.darkened(0.30),
		"hair": _hair_color(avatar),
		"gauze": PALETTE.gauze,
	}
	var parts: Array = SHAPE.build_person(avatar, body, palette)
	var params: Dictionary = SHAPE.skeleton_params(avatar, body)
	if USE_RIG_GEOMETRY:
		rig = RIG.new()
		rig.build(_parts_root, parts, cell, {}, SHAPE.rig_spec_for(params))
		rig.set_state(state)
		rig.animate(0.0)
		last_stats = rig.last_bone_stats.duplicate()
	else:
		# 盒体路径：整身一次栅格化，位置由同一套部件坐标决定（已验证不错位）。
		# 骨架缺陷未修好之前，可见渲染走这条；参数化骨架仍用于身高缩放。
		# 先把骨架建出来（不放几何）：动画接口与探针都依赖 bones。
		rig = RIG.new()
		rig.build(_parts_root, [], cell, {}, SHAPE.rig_spec_for(params))
		var ok := _build_voxel(avatar)
		if not ok:
			# 兜底：直接用旧的 build()（大盒子路径），保证任何角色都画得出来
			build(avatar, "coarse", body)
			last_stats = last_stats.duplicate()
		var cells_n := 0
		var stack: Array = [_parts_root]
		while not stack.is_empty():
			var node: Node = stack.pop_back()
			for m in node.get_children():
				if m is MultiMeshInstance3D:
					cells_n += (m as MultiMeshInstance3D).multimesh.instance_count
				elif m is MeshInstance3D:
					cells_n += 1
				if m is Node and m.get_child_count() > 0:
					stack.append(m)
		last_stats["bones"] = rig.bones.size()
		last_stats["cells"] = maxi(cells_n,
			int(last_stats.get("surface_cells", last_stats.get("cells", 0))))
		last_stats["chunks"] = 1
		var k := clampf(float(params.get("h", 1.0)), 0.90, 1.10)
		_parts_root.scale = Vector3.ONE * k
	last_stats["detail"] = "rig"
	last_stats["distinct_colors"] = 0
	# 从部件盒直接算包围盒：预览相机要用它取景，否则框到空处（预览一片空白）。
	var lo := Vector3(9.0, 9.0, 9.0)
	var hi := Vector3(-9.0, -9.0, -9.0)
	for prt in parts:
		var c: Vector3 = (prt as Dictionary).get("center", Vector3.ZERO)
		var sz: Vector3 = (prt as Dictionary).get("size", Vector3.ZERO)
		lo = Vector3(minf(lo.x, c.x - sz.x * 0.5), minf(lo.y, c.y - sz.y * 0.5), minf(lo.z, c.z - sz.z * 0.5))
		hi = Vector3(maxf(hi.x, c.x + sz.x * 0.5), maxf(hi.y, c.y + sz.y * 0.5), maxf(hi.z, c.z + sz.z * 0.5))
	last_stats["width_m"] = hi.x - lo.x
	last_stats["height_m"] = hi.y - lo.y
	last_stats["depth_m"] = hi.z - lo.z
	last_stats["bounds"] = [lo.x, lo.y, lo.z, hi.x, hi.y, hi.z]
	signature = "%d|%d" % [int(last_stats.get("cells", 0)), parts.size()]

func _process(delta: float) -> void:
	if rig != null:
		rig.animate(delta)

func _build_legs(avatar: Dictionary, foot_y: float, leg_h: float) -> void:
	var legs: Dictionary = avatar.get("legs", {})
	var upper_size: Array = legs.get("upper", [0.14, 0.32, 0.14])
	var lower_size: Array = legs.get("lower", [0.12, 0.30, 0.12])
	var stance: float = float(legs.get("stance", 0.0))
	# 髂宽影响两腿间距，肢体粗细影响腿围
	var hip_m := _body_mult(avatar, "hip")
	var limb_m := _body_mult(avatar, "limb")
	var hip_offset: float = (0.11 + stance) * hip_m
	var upper_h: float = float(upper_size[1])
	var lower_h: float = float(lower_size[1])
	var cloth_color: Color = _cloth_color(avatar)
	for side in [-1.0, 1.0]:
		var x: float = side * hip_offset
		# 大腿
		_add_box(Vector3(x, foot_y + lower_h + upper_h * 0.5, 0.0),
			Vector3(float(upper_size[0]) * limb_m, upper_h, float(upper_size[2]) * limb_m), cloth_color)
		# 小腿
		_add_box(Vector3(x, foot_y + lower_h * 0.5, 0.0),
			Vector3(float(lower_size[0]) * limb_m, lower_h, float(lower_size[2]) * limb_m), cloth_color.darkened(0.08))
		# 脚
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
				cloth_color.lightened(0.06))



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
	# 旧实现只读 "shade"，而数据里用的是 "color"，于是所有发色都退回默认近黑：
	# 既让"中性灰预览发型"失效，也让发色变体完全看不出来。
	var raw := str(hc.get("color", ""))
	if raw == "":
		raw = str(hc.get("shade", ""))
	if raw != "":
		if not raw.begins_with("#"):
			raw = "#" + raw
		return Color(raw)
	return Color("2b2926")

## 体型倍率：肩宽/髂宽/胸廓/肢体粗细各自独立
func _body_mult(avatar: Dictionary, key: String) -> float:
	var pd: Dictionary = avatar.get("proportions", {})
	match key:
		"shoulder": return float(pd.get("shoulder_mult", 1.0))
		"hip": return float(pd.get("hip_mult", 1.0))
		"chest": return float(pd.get("chest_mult", 1.0))
		"limb": return float(pd.get("limb_mult", 1.0))
	return 1.0

## 躯干：主体 + 衣物加厚
func _build_torso(avatar: Dictionary, leg_top: float, torso_h: float) -> void:
	var torso: Dictionary = avatar.get("torso", {})
	var size: Array = torso.get("size", [0.46, 0.58, 0.26])
	var cloth: Dictionary = avatar.get("clothing", {})
	var thickness: float = float(cloth.get("thickness", 0.03))
	var oversized: float = float(cloth.get("oversized", 0.0))
	# 体型：肩宽影响横向，胸廓影响纵深
	var sw := _body_mult(avatar, "shoulder")
	var cd := _body_mult(avatar, "chest")
	var body_w: float = (float(size[0]) + thickness * 2.0 + oversized) * sw
	var body_d: float = (float(size[2]) + thickness * 2.0 + oversized) * cd
	var color: Color = _cloth_color(avatar)
	var center := Vector3(0.0, leg_top + torso_h * 0.5, 0.0)
	# 外层衣物
	_add_box(center, Vector3(body_w, torso_h, body_d), color)
	# 内层衣领（露出的部分）
	_add_box(Vector3(0.0, leg_top + torso_h - 0.04, 0.0),
		Vector3(float(size[0]) * 0.7, 0.06, float(size[2]) * 0.7), PALETTE.cloth_dark)
	# 领口与衣缝：细档位读得出来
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
	if str(cloth.get("id", "")) in ["cloth_apron", "cloth_layered", "cloth_coat_long"]:
		var extra: float = 0.26 if str(cloth.get("id", "")) == "cloth_coat_long" else 0.12
		_add_box(Vector3(0.0, leg_top - extra * 0.5, 0.0),
			Vector3(body_w * 0.94, extra, body_d * 0.94), color.darkened(0.06))

## 手臂：肩、上臂、前臂、手
func _build_arms(avatar: Dictionary, leg_top: float, torso_h: float) -> void:
	var arms: Dictionary = avatar.get("arms", {})
	var upper_size: Array = arms.get("upper", [0.11, 0.26, 0.11])
	var lower_size: Array = arms.get("lower", [0.10, 0.24, 0.10])
	var inward: float = float(arms.get("inward", 0.0))
	var torso_size: Array = (avatar.get("torso", {}) as Dictionary).get("size", [0.46, 0.58, 0.26])
	var limb_arm := _body_mult(avatar, "limb")
	var shoulder_x: float = (float(torso_size[0]) * 0.5 + float(upper_size[0]) * 0.5 + 0.01) * _body_mult(avatar, "shoulder")
	var upper_h: float = float(upper_size[1])
	var lower_h: float = float(lower_size[1])
	var color: Color = _cloth_color(avatar).darkened(0.04)
	var shoulder_y: float = leg_top + torso_h - upper_h * 0.5 - 0.03
	for side in [-1.0, 1.0]:
		var x: float = side * shoulder_x
		# 上臂
		_add_box(Vector3(x, shoulder_y, 0.0),
			Vector3(float(upper_size[0]) * limb_arm, upper_h, float(upper_size[2]) * limb_arm), color)
		# 前臂（稍微内收）
		var fore_x: float = x - side * inward
		_add_box(Vector3(fore_x, shoulder_y - upper_h * 0.5 - lower_h * 0.5, 0.0),
			Vector3(lower_size[0], lower_h, lower_size[2]), color)
		# 手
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
				color.lightened(0.08))

## 头：头体 + 面部遮挡件。没有眼睛、没有嘴。
## 肤色：基础色 × 身体状况。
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

	# 面部遮挡：这是读人的关键
	var cover: Dictionary = avatar.get("face_cover", {})
	var opacity: float = float(cover.get("opacity", 0.0))
	if opacity <= 0.01:
		return
	var csize: Array = cover.get("size", [0.44, 0.20, 0.06])
	var offset: Array = cover.get("offset", [0, 0, 0.21])
	var cover_color: Color = PALETTE.mask
	match str(cover.get("id", "")):
		"cover_gauze":
			cover_color = PALETTE.gauze
		"cover_visor":
			cover_color = PALETTE.visor
		"cover_scarf":
			cover_color = _cloth_color(avatar).lightened(0.1)
	cover_color = cover_color.lerp(skin_tone, 1.0 - opacity)
	_add_box(Vector3(float(offset[0]), center_y + float(offset[1]), float(offset[2])),
		Vector3(float(csize[0]), float(csize[1]), float(csize[2])), cover_color)

## 配件：挂绳、包、工具带、手持物
func _build_accessory(avatar: Dictionary, leg_top: float, torso_h: float, torso_top: float) -> void:
	var acc: Dictionary = avatar.get("accessory", {})
	var attach: String = str(acc.get("attach", ""))
	if attach == "":
		return
	var size: Array = acc.get("size", [0.1, 0.14, 0.02])
	var dims := Vector3(float(size[0]), float(size[1]), float(size[2]))
	var torso_size: Array = (avatar.get("torso", {}) as Dictionary).get("size", [0.46, 0.58, 0.26])
	var color: Color = PALETTE.bag
	match str(acc.get("id", "")):
		"acc_lanyard":
			color = PALETTE.paper
			var pos := Vector3(0.0, torso_top - 0.10, float(torso_size[2]) * 0.5 + 0.02)
			_add_box(pos, dims, color)
			# 挂绳
			_add_box(Vector3(0.0, torso_top - 0.02, float(torso_size[2]) * 0.5 + 0.02),
				Vector3(0.02, 0.14, 0.02), PALETTE.cloth_dark)
		"acc_shoulder_bag":
			color = PALETTE.bag
			_add_box(Vector3(float(torso_size[0]) * 0.5 + 0.06, leg_top + torso_h * 0.62, 0.02),
				dims, color)
			_add_box(Vector3(float(torso_size[0]) * 0.22, torso_top - 0.10, 0.0),
				Vector3(0.03, 0.34, 0.03), PALETTE.cloth_dark)
		"acc_tool_belt":
			color = PALETTE.belt
			_add_box(Vector3(0.0, leg_top + 0.06, 0.0), dims, color)
		"acc_notebook":
			color = PALETTE.paper
			_add_box(Vector3(float(torso_size[0]) * 0.5 + 0.14, leg_top + torso_h * 0.36, 0.03),
				dims, color)
		"acc_cup":
			color = PALETTE.cup
			_add_box(Vector3(-(float(torso_size[0]) * 0.5 + 0.14), leg_top + torso_h * 0.36, 0.03),
				dims, color)
		"acc_headset":
			color = PALETTE.metal
			_add_box(Vector3(0.0, torso_top + 0.02, 0.0), dims, color)
		"acc_bandage":
			color = PALETTE.gauze
			_add_box(Vector3(-(float(torso_size[0]) * 0.5 + 0.14), leg_top + torso_h * 0.30, 0.03),
				dims, color)

## 姿态：倾身、偏头、重心偏移
func _apply_posture(avatar: Dictionary, torso_center_y: float) -> void:
	var posture: Dictionary = avatar.get("posture", {})
	var lean: float = float(posture.get("lean", 0.0)) + float((avatar.get("torso", {}) as Dictionary).get("lean", 0.0))
	var head_tilt: float = float(posture.get("head_tilt", 0.0))
	var weight_shift: float = float(posture.get("weight_shift", 0.0))
	if absf(lean) > 0.001:
		_parts_root.rotation.x = -lean
	if absf(weight_shift) > 0.001:
		_parts_root.position.x = weight_shift
	if absf(head_tilt) > 0.001:
		# 只偏头：找 head 对应的节点单独转
		for child in _parts_root.get_children():
			if str(child.get_meta("slot", "")) == "head":
				child.rotation.z = head_tilt
				break

func _cloth_color(avatar: Dictionary) -> Color:
	var cloth: Dictionary = avatar.get("clothing", {})
	var shade_id: String = str(cloth.get("shade", "work_a"))
	var shades: Dictionary = _load_shades()
	if shades.has(shade_id):
		return Color(str(shades[shade_id]))
	match shade_id:
		"work_a": return PALETTE.cloth_mid
		"work_b": return PALETTE.cloth_dark
		"work_c": return PALETTE.cloth_light
		"work_d": return PALETTE.cloth_light
		"work_e": return PALETTE.cloth_dark
	return PALETTE.cloth_worn

var _shades_cache: Dictionary = {}

func _load_shades() -> Dictionary:
	if not _shades_cache.is_empty():
		return _shades_cache
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/avatar/parts.json"))
	if parsed is Dictionary:
		_shades_cache = parsed.get("shades", {})
	return _shades_cache

## 添加一个体素盒。复用 mesh 尺寸缓存，避免每次新建。
## 收集模式下只记录，不建节点——这是体素细化管线复用同一套部件定义的关键。
func _add_box(center: Vector3, size: Vector3, color: Color, slot: String = "") -> MeshInstance3D:
	if collect:
		collected.append({"center": center, "size": size, "color": color, "slot": slot})
		return null
	var mi := MeshInstance3D.new()
	var key := "%.3f_%.3f_%.3f" % [size.x, size.y, size.z]
	var mesh: BoxMesh
	if _mesh_cache.has(key):
		mesh = _mesh_cache[key]
	else:
		mesh = BoxMesh.new()
		mesh.size = size
		_mesh_cache[key] = mesh
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	mat.metallic = 0.0
	mi.material_override = mat
	mi.position = center
	if slot != "":
		mi.set_meta("slot", slot)
	_parts_root.add_child(mi)
	return mi

## 只导出部件盒（不建节点）：给体素管线 / 探针 / 外部渲染用
func parts_of(avatar: Dictionary, cell: float = -1.0) -> Array:
	var prev_collect := collect
	var prev := collected
	var prev_cell := cell_size
	var prev_face := face_style
	collect = true
	collected = []
	# 面部风格来自 avatar 本身；不设置的话"简化面部"在导出路径里永远不会生效
	face_style = str(avatar.get("face_style", FACE_DEFAULT))
	if cell > 0.0:
		cell_size = cell
	_emit_parts(avatar)
	var out := collected
	collect = prev_collect
	collected = prev
	cell_size = prev_cell
	face_style = prev_face
	return out

## 共用的部件发发射顺序（coarse 与 voxel 都走这里，保证两种模式几何一致）
func _emit_parts(avatar: Dictionary) -> void:
	var proportions: Dictionary = avatar.get("proportions", {})
	var torso_h: float = float(proportions.get("torso_h", 0.58))
	var leg_h: float = float(proportions.get("leg_h", 0.62))
	var head_size: Array = (avatar.get("head", {}) as Dictionary).get("size", [0.42, 0.44, 0.42])

	var foot_y := 0.0
	var leg_top := foot_y + leg_h
	var torso_center_y := leg_top + torso_h * 0.5
	var head_center_y := leg_top + torso_h + float(head_size[1]) * 0.5 + 0.02

	_build_legs(avatar, foot_y, leg_h)
	_build_torso(avatar, leg_top, torso_h)
	_build_arms(avatar, leg_top, torso_h)
	_build_head(avatar, head_center_y)
	_build_hair(avatar, head_center_y, head_size)
	_build_accessory(avatar, leg_top, torso_h, leg_top + torso_h)
	if not collect:
		_apply_posture(avatar, torso_center_y)

## 细体素构建：收集 → 栅格化 → 表面剔除 → MultiMesh
func _build_voxel(avatar: Dictionary) -> bool:
	var boxes := parts_of(avatar)
	if boxes.size() < 4:
		return false
	var vox := BODY.voxelize(boxes, cell_size)
	var surf := BODY.surface_cells(vox.get("cells", {}))
	# 护栏：格数过多说明格子太细或角色异常，退回 coarse 而不是卡死
	if surf.is_empty() or surf.size() > 9000:
		return false
	vox["cells"] = surf
	var node := BODY.emit(_parts_root, vox)
	last_stats = BODY.stats(vox)
	last_stats["detail"] = "voxel"
	last_stats["parts"] = boxes.size()
	# 姿态仍按整体系变换施加（体素已合并成整体，不能逐部件转）
	_apply_posture_voxel(avatar, node)
	return true

## 体态：基础姿态 + 身体状况。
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
		node.position.y = -sink

## 给预览相机用的包围尺寸
## 体素模式下没有 BoxMesh 子节点，必须用栅格统计，否则预览相机会框到空处。
func bounds() -> Vector3:
	if (detail == "voxel" or detail == "rig") and not last_stats.is_empty():
		var bw: float = maxf(float(last_stats.get("width_m", 0.6)), float(last_stats.get("depth_m", 0.6)))
		var bh: float = float(last_stats.get("height_m", 1.7))
		var b: Array = last_stats.get("bounds", [])
		var base_y: float = 0.0
		if b is Array and (b as Array).size() >= 6:
			base_y = float(b[1])
		return Vector3(maxf(0.5, bw), maxf(1.2, base_y + bh), maxf(0.5, bw))
	var h := 0.0
	var w := 0.6
	for child in _parts_root.get_children():
		if child is MeshInstance3D and child.mesh is BoxMesh:
			var m: BoxMesh = child.mesh
			h = maxf(h, child.position.y + m.size.y * 0.5)
			w = maxf(w, absf(child.position.x) + m.size.x * 0.5)
	return Vector3(w, h, w)