extends RefCounted
## 体素角色细化管线：把 voxel_avatar 的部件盒栅格化成真正的体素格，
## 剔掉内部格，再用与建筑同一套 bevel 模板 + MultiMesh 输出。
##
## 为什么需要它：
##   之前的角色是 ~25 个独立 BoxMesh，每个自带 StandardMaterial3D。
##   结果是：同一个场景里角色和建筑的"体素感"根本不一致（建筑有倒角与缝线，
##   角色是大平板），而且每个角色 25 次 draw call。
##   本模块把角色也过一遍体素栅格：同尺寸、同倒角、同材质族，一次 draw call。
##
## 设计约束（与 voxel_avatar 保持一致）：
##   - 不新增脸谱化细节：格子里没有眼睛/嘴，遮挡件只是颜色块
##   - 格尺寸可调：0.06 m（精细）/ 0.08 m（默认，与角色 VOXEL 常量一致）
##   - 内部格不输出：只留表面，格数从"实心数万"降到"表面数千"

const CHUNK = preload("res://voxel_chunk.gd")
const DETAIL = preload("res://voxel_detail.gd")

const DEFAULT_CELL := 0.06
## 下限放开到 3.5mm：头部要用细格做五官，之前卡在 0.03 导致所有面部细节都被
## 放大成 3cm 的方块——这是"脸糙"的直接原因，不是几何写得不够细。
const MIN_CELL := 0.0035
const MAX_CELL := 0.10

## 把「部件盒」列表栅格化成体素格。
## boxes: [{center: Vector3, size: Vector3, color: Color, slot: String}]
## 返回 {cells: {Vector3i: Color}, cell: float, origin: Vector3, bounds: AABB}
static func voxelize(boxes: Array, cell: float = DEFAULT_CELL) -> Dictionary:
	cell = clampf(cell, MIN_CELL, MAX_CELL)
	var cells: Dictionary = {}
	if boxes.is_empty():
		return {"cells": cells, "cell": cell, "origin": Vector3.ZERO, "bounds": AABB()}

	# 先求总包围盒，作为栅格原点，避免不同角色格点错位
	var bounds := AABB()
	var first := true
	for b in boxes:
		var c: Vector3 = b.get("center", Vector3.ZERO)
		var s: Vector3 = b.get("size", Vector3.ONE)
		var half := s * 0.5
		var box := AABB(c - half, s)
		if first:
			bounds = box
			first = false
		else:
			bounds = bounds.merge(box)
	var origin := bounds.position

	for b in boxes:
		var center: Vector3 = b.get("center", Vector3.ZERO)
		var size: Vector3 = b.get("size", Vector3.ONE)
		var color: Color = b.get("color", Color.WHITE)
		var half := size * 0.5
		var lo := center - half
		var hi := center + half
		var i0 := Vector3i(floor((lo - origin) / cell).floor())
		var i1 := Vector3i(ceil((hi - origin) / cell).ceil())
		for ix in range(i0.x, i1.x + 1):
			for iy in range(i0.y, i1.y + 1):
				for iz in range(i0.z, i1.z + 1):
					var p := origin + Vector3(ix, iy, iz) * cell
					# 只收格心落在盒内的格：盒边界不会被邻居重复吞掉
					if p.x < lo.x or p.x > hi.x:
						continue
					if p.y < lo.y or p.y > hi.y:
						continue
					if p.z < lo.z or p.z > hi.z:
						continue
					var key := Vector3i(ix, iy, iz)
					# 后写入的覆盖先写入：配件/遮挡件在后面，符合"最外层可见"
					cells[key] = color

	return {"cells": cells, "cell": cell, "origin": origin, "bounds": bounds}

## 只保留表面格：六邻域里只要有一个是空的，就可见。
static func surface_cells(cells: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for key in cells:
		var k: Vector3i = key
		var exposed := false
		for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0),
				Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
			if not cells.has(k + d):
				exposed = true
				break
		if exposed:
			out[k] = cells[k]
	return out

## 把表面格写进场景：一个 VoxelChunk（内部按材质族分桶，通常只有 1–2 个桶）。
## parent 下会新建一个 Node3D，便于整体旋转/偏移（姿态）。
static func emit(parent: Node3D, vox: Dictionary, material_table: Dictionary = {}) -> Node3D:
	var root := Node3D.new()
	root.name = "VoxelBody"
	parent.add_child(root)

	var cells: Dictionary = vox.get("cells", {})
	var cell := float(vox.get("cell", DEFAULT_CELL))
	var origin: Vector3 = vox.get("origin", Vector3.ZERO)
	if cells.is_empty():
		return root

	var template := DETAIL.build_mesh(0.012, 0.004)
	var palette := material_table
	if palette.is_empty():
		palette = _default_palette()
	var chunk = CHUNK.new()
	chunk.configure(template, palette)
	root.add_child(chunk)

	# 每一格用略小于 cell 的尺寸，留出缝线（与建筑同参数）
	var side := cell * 0.96
	var size := Vector3(side, side, side)
	for key in cells:
		var k: Vector3i = key
		var center := origin + Vector3(k) * cell
		chunk.add_voxel(center, size, _family_for_color(cells[k]), cells[k])
	chunk.commit()
	return root

## 材质族：把角色配色归到 voxel_detail 已有的族里，避免另起一套
static func _family_for_color(c: Color) -> String:
	# 金属/浅色遮盖件走 metal，其余走 finish
	if c.v > 0.72 and c.s < 0.18:
		return "metal"
	if c.v > 0.62:
		return "finish"
	return "structure"

static func _default_palette() -> Dictionary:
	var out := {}
	for family in ["structure", "finish", "metal", "floor", "fixture"]:
		out[family] = DETAIL.make_material(family, 0.15, 7)
	return out

## 统计：给探针用
static func stats(vox: Dictionary) -> Dictionary:
	var cells: Dictionary = vox.get("cells", {})
	var surf := surface_cells(cells)
	var cell := float(vox.get("cell", DEFAULT_CELL))
	var bounds: AABB = vox.get("bounds", AABB())
	var slots := {}
	for key in surf:
		slots[str(surf[key])] = int(slots.get(str(surf[key]), 0)) + 1
	return {
		"cell": cell,
		"solid_cells": cells.size(),
		"surface_cells": surf.size(),
		"surface_ratio": snappedf(float(surf.size()) / maxf(1.0, float(cells.size())), 0.01),
		"height_m": snappedf(bounds.size.y, 0.01),
		"width_m": snappedf(bounds.size.x, 0.01),
		"depth_m": snappedf(bounds.size.z, 0.01),
		"distinct_colors": slots.size(),
		"bounds": [snappedf(bounds.position.x, 0.01), snappedf(bounds.position.y, 0.01),
			snappedf(bounds.position.z, 0.01), snappedf(bounds.size.x, 0.01),
			snappedf(bounds.size.y, 0.01), snappedf(bounds.size.z, 0.01)],
	}