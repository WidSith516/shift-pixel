import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\voxel_avatar.gd")
s = p.read_text(encoding="utf-8")
orig = len(s)

# ── 1. 常量与成员：收集模式 + 体素模式 ──
old = '''const VOXEL := 0.08  # 体素边长（米）；1.7m 高 ≈ 21 格

var _parts_root: Node3D
var _mesh_cache: Dictionary = {}'''
new = '''const VOXEL := 0.08  # 体素边长（米）；1.7m 高 ≈ 21 格

## 细化管线：把同一份部件盒栅格化成真体素格，再用建筑那套 bevel+MultiMesh 输出。
## "coarse" = 旧的大盒子（每部件一个 BoxMesh）
## "voxel"  = 细体素格（默认，与建筑同一套表面语言）
## "auto"   = 格数可控时用 voxel，否则退回 coarse
const BODY = preload("res://voxel_body.gd")
const DETAIL_DEFAULT := "voxel"
const CELL_DEFAULT := 0.06

var _parts_root: Node3D
var _mesh_cache: Dictionary = {}
## 收集模式：只记录部件盒，不实例化节点。供体素管线复用同一份几何定义。
var collect := false
var collected: Array = []
var detail: String = DETAIL_DEFAULT
var cell_size: float = CELL_DEFAULT
var last_stats: Dictionary = {}'''
assert old in s
s = s.replace(old, new, 1)

# ── 2. build() 支持细节模式 ──
old2 = '''## 主入口：根据 avatar 字典拼出整个人
func build(avatar: Dictionary) -> void:
	if _parts_root == null:
		_ready()
	for child in _parts_root.get_children():
		child.queue_free()
'''
new2 = '''## 主入口：根据 avatar 字典拼出整个人
## mode: "voxel"（默认，细体素）/ "coarse"（旧大盒子）/ "auto"
func build(avatar: Dictionary, mode: String = "") -> void:
	if _parts_root == null:
		_ready()
	detail = mode if mode != "" else DETAIL_DEFAULT
	for child in _parts_root.get_children():
		child.queue_free()

	# 细体素模式：先收集部件盒 → 栅格化 → 一次 MultiMesh 输出。
	# 失败或格数失控时自动退回 coarse，保证任何角色都画得出来。
	if detail == "voxel" or detail == "auto":
		if _build_voxel(avatar):
			return
		detail = "coarse"
'''
assert old2 in s
s = s.replace(old2, new2, 1)

# ── 3. 收集模式下 _add_box 只记录 ──
old3 = '''## 添加一个体素盒。复用 mesh 尺寸缓存，避免每次新建。
func _add_box(center: Vector3, size: Vector3, color: Color, slot: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()'''
new3 = '''## 添加一个体素盒。复用 mesh 尺寸缓存，避免每次新建。
## 收集模式下只记录，不建节点——这是体素细化管线复用同一套部件定义的关键。
func _add_box(center: Vector3, size: Vector3, color: Color, slot: String = "") -> MeshInstance3D:
	if collect:
		collected.append({"center": center, "size": size, "color": color, "slot": slot})
		return null
	var mi := MeshInstance3D.new()'''
assert old3 in s
s = s.replace(old3, new3, 1)

# ── 4. 追加体素构建与部件导出 ──
old4 = '''## 给预览相机用的包围尺寸
func bounds() -> Vector3:'''
new4 = '''## 只导出部件盒（不建节点）：给体素管线 / 探针 / 外部渲染用
func parts_of(avatar: Dictionary) -> Array:
	var prev_collect := collect
	var prev := collected
	collect = true
	collected = []
	_emit_parts(avatar)
	var out := collected
	collect = prev_collect
	collected = prev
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

func _apply_posture_voxel(avatar: Dictionary, node: Node3D) -> void:
	if node == null:
		return
	var posture: Dictionary = avatar.get("posture", {})
	var lean: float = float(posture.get("lean", 0.0)) + float((avatar.get("torso", {}) as Dictionary).get("lean", 0.0))
	var weight_shift: float = float(posture.get("weight_shift", 0.0))
	if absf(lean) > 0.001:
		node.rotation.x = -lean
	if absf(weight_shift) > 0.001:
		node.position.x = weight_shift

## 给预览相机用的包围尺寸
func bounds() -> Vector3:'''
assert old4 in s
s = s.replace(old4, new4, 1)

p.write_text(s, encoding="utf-8")
print("voxel_avatar patched, delta:", len(s) - orig)