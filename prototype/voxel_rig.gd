extends RefCounted
## 骨骼与程序化动画。
##
## 不是蒙皮骨骼：每个骨节挂自己的体素块（VoxelChunk），绕关节旋转。
## 这样做的代价是关节处会有轻微缝隙，好处是不需要权重、不需要导入模型，
## 而且和现有 voxel_body 管线完全兼容。
##
## 动作由 anim_state 驱动：
##   idle   站立呼吸 + 重心微摆
##   walk   行走（腿前后摆、手臂反向、身体上下起伏）
##   carry  搬运（双臂前举、身体后仰）
##   sit    坐姿（大腿水平、小腿垂下）
##   lean   靠墙（骨盆偏移 + 上身侧倾）
##   reach  伸手（单臂前伸）
##
## 所有动作都是时间的确定函数，不用随机数，便于测试与回放。

const SHAPE = preload("res://body_shape.gd")
const BODY = preload("res://voxel_body.gd")
const FACE = preload("res://voxel_geometry.gd")

const BEVEL_W := 0.012
const BEVEL_D := 0.004

var root: Node3D
var bones: Dictionary = {}          # name -> Node3D
var chunks: Dictionary = {}         # name -> Node3D
var anim_state: String = "idle"
var anim_clock: float = 0.0
var anim_speed: float = 1.0
var material_table: Dictionary = {}
var last_bone_stats: Dictionary = {}
## 每个骨节 chunk 的局部包围盒（写后自检用，见 _emit_chunk）
var last_chunk_bounds: Dictionary = {}
var spec: Dictionary = {}


## 建立骨骼层级与几何。
## parts 来自 body_shape.build_person()，每项带 bone 字段。
## spec_override：参数化骨架（不同身高/腿长/肩宽的关节位置），不传则用默认比例。
func build(parent: Node3D, parts: Array, cell: float, mats: Dictionary = {},
		spec_override: Dictionary = {}) -> void:
	clear()
	last_chunk_bounds = {}
	material_table = mats if not mats.is_empty() else _default_materials()
	spec = spec_override if not spec_override.is_empty() else SHAPE.rig_spec()
	root = Node3D.new()
	root.name = "Rig"
	parent.add_child(root)

	# 1. 建骨节（父先于子：spec 顺序已保证）
	for bone_name in spec:
		var info: Dictionary = spec[bone_name]
		var joint: Vector3 = info.get("joint", Vector3.ZERO)
		var parent_name := str(info.get("parent", ""))
		var parent_node: Node3D = root
		var offset := joint
		if parent_name != "" and bones.has(parent_name):
			parent_node = bones[parent_name]
			var pj: Vector3 = (spec[parent_name] as Dictionary).get("joint", Vector3.ZERO)
			offset = joint - pj
		var node := Node3D.new()
		node.name = "B_" + bone_name
		node.position = offset
		parent_node.add_child(node)
		bones[bone_name] = node

	# 2. 体素化：**整身共享一个体素场**（关键改动）
	# 之前每个骨节各自栅格化，块与块之间必然出现缝隙（各算各的表面），
	# 看起来就是"零件没组装"。现在先把全身的部件盒合成一个场、只做一次表面剔除，
	# 再按"体素中心落在哪个部件盒"把表面格分配给骨节——
	# 于是相邻骨节共享同一批体素，几何天然连成一体。
	# 头部/颈部单独用更细的格（head_detail），保证头雕能读出五官。
	var head_cell := clampf(cell * 0.15, 0.0032, 0.010)
	# 头发单独一组、用更粗的格：极长发（到腰/到脚）在 4mm 下会爆体素量，
	# 而头发是大块造型，7mm 完全够用，且不需要骨骼物理。
	var hair_cell := clampf(cell * 0.26, 0.0045, 0.012)
	var head_parts: Array = []
	var hair_parts: Array = []
	var body_parts: Array = []
	for p in parts:
		var b := str((p as Dictionary).get("bone", ""))
		var sl := str((p as Dictionary).get("slot", ""))
		if sl.begins_with("hair"):
			hair_parts.append(p)
		elif b == "head" or b == "neck":
			head_parts.append(p)
		else:
			body_parts.append(p)

	var total_cells := 0
	total_cells += _rasterize_group(body_parts, cell)
	total_cells += _rasterize_group(head_parts, head_cell)
	# 头发挂同一个 head 骨，但用独立 chunk 名，避免覆盖 head 的统计
	total_cells += _rasterize_group(hair_parts, hair_cell, "_hair")

	last_bone_stats = {"bones": bones.size(), "chunks": chunks.size(), "cells": total_cells,
		"cell": cell, "head_cell": head_cell, "chunk_bounds": last_chunk_bounds}

## 把一个部件组烘成一个体素场，再按骨节切分输出。
## 返回本组体素格数。
func _rasterize_group(group: Array, cell: float, suffix: String = "") -> int:
	if group.is_empty():
		return 0
	# ① 共用一套格点：先求整组的公共原点，所有骨节都往同一个网格里写，
	#    这样不同骨节的格子是「同一个空间里的邻居」，而不是各自平移过的坐标系。
	var lo_all := Vector3(INF, INF, INF)
	var hi_all := Vector3(-INF, -INF, -INF)
	for p in group:
		var d: Dictionary = p
		var c: Vector3 = d.get("center", Vector3.ZERO)
		var s: Vector3 = d.get("size", Vector3.ONE * 0.05)
		lo_all = Vector3(minf(lo_all.x, c.x - s.x * 0.5), minf(lo_all.y, c.y - s.y * 0.5),
			minf(lo_all.z, c.z - s.z * 0.5))
		hi_all = Vector3(maxf(hi_all.x, c.x + s.x * 0.5), maxf(hi_all.y, c.y + s.y * 0.5),
			maxf(hi_all.z, c.z + s.z * 0.5))
	var origin := lo_all

	# ② 逐骨节栅格化（归属清晰：谁的盒子写谁的格），但全部写进同一坐标系
	var per_bone: Dictionary = {}
	for p in group:
		var d: Dictionary = p
		var bname := str(d.get("bone", ""))
		if bname == "" or not bones.has(bname):
			continue
		var c: Vector3 = d.get("center", Vector3.ZERO)
		var s: Vector3 = d.get("size", Vector3.ONE * 0.05)
		var col: Color = d.get("color", Color.WHITE)
		# 可选旋转（发片可以斜放）：rot = 欧拉角（度）
		var rot: Vector3 = d.get("rot", Vector3.ZERO)
		if not per_bone.has(bname):
			per_bone[bname] = {}
		var bucket: Dictionary = per_bone[bname]
		var half := s * 0.5
		var has_rot: bool = rot != Vector3.ZERO
		var basis := Basis()
		var ext := half
		if has_rot:
			basis = Basis.from_euler(Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y),
				deg_to_rad(rot.z)))
			ext = Vector3(
				absf(basis.x.x) * half.x + absf(basis.y.x) * half.y + absf(basis.z.x) * half.z,
				absf(basis.x.y) * half.x + absf(basis.y.y) * half.y + absf(basis.z.y) * half.z,
				absf(basis.x.z) * half.x + absf(basis.y.z) * half.y + absf(basis.z.z) * half.z)
		var blo := c - ext
		var bhi := c + ext
		var i0 := ((blo - origin) / cell).floor()
		var i1 := ((bhi - origin) / cell).ceil()
		var inv := basis.transposed()
		for ix in range(int(i0.x), int(i1.x) + 1):
			for iy in range(int(i0.y), int(i1.y) + 1):
				for iz in range(int(i0.z), int(i1.z) + 1):
					var pc := origin + (Vector3(ix, iy, iz) + Vector3.ONE * 0.5) * cell
					if has_rot:
						var lp := inv * (pc - c)
						if absf(lp.x) > half.x or absf(lp.y) > half.y or absf(lp.z) > half.z:
							continue
					else:
						if pc.x < blo.x or pc.x > bhi.x:
							continue
						if pc.y < blo.y or pc.y > bhi.y:
							continue
						if pc.z < blo.z or pc.z > bhi.z:
							continue
					bucket[Vector3i(ix, iy, iz)] = col

	# ③ 全身占用集合：用来判断某个面「朝外」还是「朝另一个骨节」
	#    只剔除**同骨节内部**的面；朝其他骨节的面照样输出，
	#    因此块与块之间不会出现可见的缝（这是"零件分离"的直接原因）。
	var occupied: Dictionary = {}
	for bn in per_bone:
		for k in (per_bone[bn] as Dictionary):
			occupied[k] = true

	var total := 0
	var dirs := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0),
		Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
	for bone_name in per_bone:
		var own: Dictionary = per_bone[bone_name]
		var surface: Dictionary = {}
		for k in own:
			var kk: Vector3i = k
			var exposed := false
			for dv in dirs:
				if not own.has(kk + dv):
					exposed = true
					break
			if exposed:
				surface[kk] = own[kk]
		if surface.is_empty():
			continue
		total += surface.size()
		var joint: Vector3 = (spec[bone_name] as Dictionary).get("joint", Vector3.ZERO)
		var node := _emit_chunk(bones[bone_name], surface, cell, origin, joint)
		chunks[bone_name + suffix] = node
	if OS.has_environment("DBG_RAST"):
		print("RAST group=", group.size(), " cell=", cell, " bones=", per_bone.size(),
			" occ=", occupied.size(), " assigned=", per_bone.keys())
	return total

## 最近的骨节（按关节到该点的距离，确定性：同距离时按名字排序取前者）
func _nearest_bone(world_pt: Vector3) -> String:
	var best := ""
	var best_d := INF
	var names: Array = spec.keys()
	names.sort()
	for n in names:
		var j: Vector3 = (spec[n] as Dictionary).get("joint", Vector3.ZERO)
		var d := j.distance_squared_to(world_pt)
		if d < best_d - 1e-9:
			best_d = d
			best = str(n)
	return best


## 输出一个骨节的体素块。
## 重写原因：原实现用 MultiMesh 写入实例变换，实测读回全是单位变换（几何塌成一块
## 并停在 holder 的偏移位置上，表现为"手臂举在头两侧"）。
## 现在直接烘一张 ArrayMesh：每个体素 6 个面、顶点色着色，几何与坐标一一对应，
## 并且把"几何包围盒 vs 期望包围盒"写进 stats 供探针做写后自检。
func _emit_chunk(parent: Node3D, cells: Dictionary, cell: float, origin: Vector3,
		shift: Vector3 = Vector3.ZERO) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Chunk"
	parent.add_child(holder)
	if cells.is_empty():
		return holder
	# voxelize 返回的 key 是"相对于 origin 的 0 基格"，必须把 origin 加回来，
	# 否则整块几何会偏移一个包围盒高度（手臂漂到肩上就是这个原因）。
	var base := origin - shift
	var lo := Vector3(9e9, 9e9, 9e9)
	var hi := Vector3(-9e9, -9e9, -9e9)
	for k in cells.keys():
		var p := base + Vector3(k) * cell
		lo = Vector3(minf(lo.x, p.x), minf(lo.y, p.y), minf(lo.z, p.z))
		hi = Vector3(maxf(hi.x, p.x + cell), maxf(hi.y, p.y + cell), maxf(hi.z, p.z + cell))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := cell * 0.5
	var q := cell * 0.5 * 0.98
	for k in cells.keys():
		var col: Color = cells[k]
		var c := base + Vector3(k) * cell + Vector3.ONE * half
		# 六个面（不剔内部面：surface_cells 已经去过内部，这里保持简单可校验）
		for face in _CUBE_FACES:
			var n: Vector3 = face[0]
			var a: Vector3 = c + (face[1] as Vector3) * q
			var b: Vector3 = c + (face[2] as Vector3) * q
			var d: Vector3 = c + (face[3] as Vector3) * q
			var e: Vector3 = c + (face[4] as Vector3) * q
			for v in [[a, n], [b, n], [d, n], [b, n], [e, n], [d, n]]:
				st.set_normal(v[1])
				st.set_color(col)
				st.add_vertex(v[0])
	var mesh: ArrayMesh = st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "Voxels"
	mi.mesh = mesh
	mi.material_override = material_table.get("voxel", null)
	if mi.material_override == null:
		mi.material_override = _default_materials()["voxel"]
	holder.add_child(mi)
	holder.position = Vector3.ZERO
	# 写后自检：几何包围盒（已相对关节，和 chunk 的局部空间一致）
	last_chunk_bounds[parent.name] = {
		"lo": [lo.x, lo.y, lo.z],
		"hi": [hi.x, hi.y, hi.z],
		"cells": cells.size(),
	}
	return holder

const _CUBE_FACES := [
	[Vector3.UP, Vector3(-1, 1, -1), Vector3(1, 1, -1), Vector3(-1, 1, 1), Vector3(1, 1, 1)],
	[Vector3.DOWN, Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(-1, -1, -1), Vector3(1, -1, -1)],
	[Vector3.FORWARD, Vector3(-1, -1, 1), Vector3(-1, 1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1)],
	[Vector3.BACK, Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(-1, -1, -1), Vector3(-1, 1, -1)],
	[Vector3.LEFT, Vector3(-1, -1, -1), Vector3(-1, 1, -1), Vector3(-1, -1, 1), Vector3(-1, 1, 1)],
	[Vector3.RIGHT, Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(1, -1, -1), Vector3(1, 1, -1)],
]


## 每个体素用实例色着色。BaseMaterial3D 打开 vertex_color_use_as_albedo 即可，
## 不需要写 shader（和建筑那套 ShaderMaterial 也就解耦了）。
func _default_materials() -> Dictionary:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.86
	mat.metallic = 0.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	return {"voxel": mat}


func clear() -> void:
	if root != null and is_instance_valid(root):
		root.queue_free()
	root = null
	bones.clear()
	chunks.clear()


func set_state(state: String) -> void:
	if anim_state != state:
		anim_state = state


## 每帧调用。t 是全局时间，dt 用来推进呼吸/步频。
func animate(delta: float) -> void:
	if bones.is_empty():
		return
	anim_clock += delta * anim_speed
	var t := anim_clock
	# 先复位，避免上一帧的旋转累积
	for name in bones:
		(bones[name] as Node3D).rotation = Vector3.ZERO
	(bones["hips"] as Node3D).position = _joint_offset("hips")

	match anim_state:
		"walk", "carry_walk":
			_pose_walk(t)
		"sit":
			_pose_sit(t)
		"lean":
			_pose_lean(t)
		"reach":
			_pose_reach(t)
		"carry":
			_pose_carry(t)
		_:
			_pose_idle(t)


func _joint_offset(name: String) -> Vector3:
	var joint: Vector3 = (spec[name] as Dictionary).get("joint", Vector3.ZERO)
	var parent := str((spec[name] as Dictionary).get("parent", ""))
	if parent == "" or not spec.has(parent):
		return joint
	return joint - Vector3((spec[parent] as Dictionary).get("joint", Vector3.ZERO))


func _rot(bone: String, axis: Vector3, angle: float) -> void:
	if not bones.has(bone):
		return
	var n: Node3D = bones[bone]
	n.rotation = n.rotation + axis * angle


func _pose_idle(t: float) -> void:
	var breathe := sin(t * 1.1) * 0.012
	_rot("chest", Vector3.RIGHT, breathe)
	_rot("head", Vector3.RIGHT, sin(t * 0.7) * 0.02)
	_rot("head", Vector3.UP, sin(t * 0.43) * 0.06)
	# 手臂自然下垂时略微外旋，避免贴死
	_rot("upperarm_l", Vector3.BACK, 0.045 + breathe * 0.5)
	_rot("upperarm_r", Vector3.BACK, -0.045 - breathe * 0.5)
	# 重心左右微移
	var sway := sin(t * 0.55) * 0.006
	(bones["hips"] as Node3D).position = _joint_offset("hips") + Vector3(sway, 0.0, 0.0)
	_rot("hips", Vector3.BACK, -sway * 0.6)


func _pose_walk(t: float) -> void:
	var step := t * 4.2
	var swing := sin(step)
	var lift := cos(step)
	# 腿：交替前后摆
	_rot("thigh_l", Vector3.RIGHT, swing * 0.52)
	_rot("thigh_r", Vector3.RIGHT, -swing * 0.52)
	# 膝盖：只向后弯（正角度是抬小腿）
	_rot("shin_l", Vector3.RIGHT, maxf(0.0, -swing) * 0.72)
	_rot("shin_r", Vector3.RIGHT, maxf(0.0, swing) * 0.72)
	_rot("foot_l", Vector3.RIGHT, -maxf(0.0, -swing) * 0.28)
	_rot("foot_r", Vector3.RIGHT, -maxf(0.0, swing) * 0.28)
	# 手臂：与腿反向
	_rot("upperarm_l", Vector3.RIGHT, -swing * 0.40)
	_rot("upperarm_r", Vector3.RIGHT, swing * 0.40)
	_rot("forearm_l", Vector3.RIGHT, 0.22 + maxf(0.0, swing) * 0.16)
	_rot("forearm_r", Vector3.RIGHT, 0.22 + maxf(0.0, -swing) * 0.16)
	# 躯干：上下起伏 + 轻微前倾
	var bob := absf(lift) * 0.016
	var hi: Vector3 = _joint_offset("hips")
	(bones["hips"] as Node3D).position = hi + Vector3(0.0, -bob, 0.0)
	_rot("spine", Vector3.RIGHT, 0.055)
	_rot("chest", Vector3.RIGHT, sin(step * 2.0) * 0.018)
	_rot("head", Vector3.UP, sin(step) * 0.04)


func _pose_sit(t: float) -> void:
	# 大腿抬平、小腿垂下
	_rot("thigh_l", Vector3.RIGHT, -1.45)
	_rot("thigh_r", Vector3.RIGHT, -1.45)
	_rot("shin_l", Vector3.RIGHT, 1.42)
	_rot("shin_r", Vector3.RIGHT, 1.42)
	_rot("foot_l", Vector3.RIGHT, 0.06)
	_rot("foot_r", Vector3.RIGHT, 0.06)
	# 上身前倾、手放大腿上
	_rot("spine", Vector3.RIGHT, 0.12 + sin(t * 0.8) * 0.014)
	_rot("upperarm_l", Vector3.RIGHT, 0.55)
	_rot("upperarm_r", Vector3.RIGHT, 0.55)
	_rot("forearm_l", Vector3.RIGHT, 0.62)
	_rot("forearm_r", Vector3.RIGHT, 0.62)
	var hi: Vector3 = _joint_offset("hips")
	(bones["hips"] as Node3D).position = hi + Vector3(0.0, -0.40, 0.02)
	# 坐下时髋部下沉 0.40，垂布若跟着沉会穿进大腿；把垂布骨抬回去并外撇
	if bones.has("hem"):
		var hj: Vector3 = _joint_offset("hem")
		(bones["hem"] as Node3D).position = hj + Vector3(0.0, 0.30, -0.02)
		_rot("hem", Vector3.RIGHT, -0.12)


func _pose_lean(t: float) -> void:
	# 靠墙：骨盆后移、上身后仰、一条腿抬起
	_rot("spine", Vector3.RIGHT, -0.10 + sin(t * 0.6) * 0.01)
	_rot("chest", Vector3.RIGHT, -0.06)
	_rot("thigh_l", Vector3.RIGHT, -0.55)
	_rot("shin_l", Vector3.RIGHT, 0.85)
	_rot("foot_l", Vector3.RIGHT, -0.30)
	_rot("head", Vector3.UP, sin(t * 0.37) * 0.10)
	var hi: Vector3 = _joint_offset("hips")
	(bones["hips"] as Node3D).position = hi + Vector3(0.02, -0.03, -0.10)


func _pose_carry(t: float) -> void:
	# 双臂前举，身体后仰配重，走路起伏
	var step := t * 3.6
	_rot("spine", Vector3.RIGHT, -0.09)
	_rot("upperarm_l", Vector3.RIGHT, -1.25)
	_rot("upperarm_r", Vector3.RIGHT, -1.25)
	_rot("forearm_l", Vector3.RIGHT, 1.05)
	_rot("forearm_r", Vector3.RIGHT, 1.05)
	_rot("thigh_l", Vector3.RIGHT, sin(step) * 0.34)
	_rot("thigh_r", Vector3.RIGHT, -sin(step) * 0.34)
	_rot("shin_l", Vector3.RIGHT, maxf(0.0, -sin(step)) * 0.45)
	_rot("shin_r", Vector3.RIGHT, maxf(0.0, sin(step)) * 0.45)
	var hi: Vector3 = _joint_offset("hips")
	(bones["hips"] as Node3D).position = hi + Vector3(0.0, -absf(cos(step)) * 0.012, 0.0)


func _pose_reach(t: float) -> void:
	_rot("upperarm_r", Vector3.RIGHT, -1.45)
	_rot("forearm_r", Vector3.RIGHT, 0.18)
	_rot("chest", Vector3.UP, -0.12)
	_rot("spine", Vector3.RIGHT, 0.06)
	_rot("head", Vector3.UP, -0.10)
	# 左臂自然下垂
	_rot("upperarm_l", Vector3.BACK, 0.03)


## 当前姿态的骨骼签名（测试用：确认不同动作真的不同）
func pose_signature() -> String:
	var acc := 0
	var names := bones.keys()
	names.sort()
	for n in names:
		var r: Vector3 = (bones[n] as Node3D).rotation
		var p: Vector3 = (bones[n] as Node3D).position
		acc = (acc * 131 + int(r.x * 1000.0) * 7 + int(r.y * 1000.0) * 11 + int(r.z * 1000.0) * 13 + int(p.y * 1000.0) * 17) % 1000000007
	return "%d:%d" % [bones.size(), acc]