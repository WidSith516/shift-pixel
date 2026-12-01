extends RefCounted
## pcg_habitat — 把 PCG 自由生长建筑（room-graph-v4）接进游戏的适配器。
##
## 与 habitat_layout 接口兼容（station/path/nearest/zone_at/safe_points/
## walkable/start_position/STATIONS/ZONE_NAMES），ecology_runtime 与 live_world
## 几乎零改动；差别只有一个：几何不再来自固定 2×3 方块，而是种子生成的
## 无轮廓自由布局，且**有两层楼**。
##
## 双层怎么塞进现有 2D 寻路：二层房间在"虚拟平面"上整体平移 F2_OFF，
## 楼梯 portal 之间铺一段可走桥格——寻路/避让/zone_at 全部照常工作；
## 渲染层用 world_of() 把虚拟坐标映射回真实 stacked 两层，演员过桥=上楼。

const GEN = preload("res://room_graph_generator_v5.gd")
const GEN_V4 = preload("res://room_graph_generator_v4.gd")
const VAL = preload("res://room_graph_validator_v5.gd")
const VAL_V4 = preload("res://room_graph_validator_v4.gd")

const F2_OFF := Vector2(60.0, 0.0)
const CELL := 0.5
const FLOOR_H := 3.6

const ZONE_NAMES = ["居住 / 休息", "餐厅 / 配给", "资源 / 维护", "评估 / 档案", "隔离 / 复核", "议事 / 通讯"]
## 游戏 6 区 → PCG 房型（按序找第一个存在的房）
const ZONE_ARCHETYPES := [
	["bedroom"],
	["dining_kitchen"],
	["maintenance", "storage"],
	["archive", "display"],
	["interview_a", "interview_b"],
	["common_court", "lounge", "reading", "maker", "movement"],
]
## 岗位 → (zone, 房型偏好)；名字与容量沿用 habitat_layout 的语义
const STATIONS := {
	"rest": {"zone": 0, "name": "床位与休息通道", "capacity": 2},
	"ration": {"zone": 1, "name": "配给工作台", "capacity": 2},
	"water": {"zone": 2, "name": "净水设备", "capacity": 1},
	"maintenance": {"zone": 2, "name": "设备维护面板", "capacity": 1},
	"archive": {"zone": 3, "name": "原件核查桌", "capacity": 1},
	"care": {"zone": 0, "name": "照料与替班区", "capacity": 2},
	"liaison": {"zone": 5, "name": "通讯终端", "capacity": 1},
	"social": {"zone": 5, "name": "议事桌与公共留言", "capacity": 3},
	"appeal": {"zone": 3, "name": "异议投递点", "capacity": 2},
	"isolation": {"zone": 4, "name": "隔离复核点", "capacity": 1},
}
const STATION_ROOM := {
	"rest": ["bedroom"], "ration": ["dining_kitchen"], "water": ["maintenance", "storage"],
	"maintenance": ["maintenance"], "archive": ["archive"], "care": ["lounge", "reading"],
	"liaison": ["maker", "movement"], "social": ["common_court"], "appeal": ["interview_a"],
	"isolation": ["interview_b"],
}

var manifest: Dictionary = {}
var organic := false
var grid: AStarGrid2D
var rooms_virtual: Array = []      # [{id, rect_v, floor, zone, privacy, label, archetype[, cells_v]}]
var stairs_v: Array = []           # [{p1: Vector2, p2v: Vector2}]
var seed_used := 0
var locked_rooms: Dictionary = {}
var _cell_min := Vector2i.ZERO
var ready_ok := false
var _val = VAL_V4.new()
var _room_by_id: Dictionary = {}
var _cell_zone: Dictionary = {}   # 虚拟细胞 -> zone（有机模式）
var _cell_floor: Dictionary = {}  # 虚拟细胞 -> floor（有机模式）
var _corridor_cells: Dictionary = {}
var _stair_pts: Array = []   # [{pos, floor, id, partner_id, partner}] 楼梯口两端的落点
var _bridge_cells: Dictionary = {}  # 跨层的楼梯桥接格（唯一合法上下通道）

func content_layer() -> Dictionary:
	return (manifest.get("content_layer", {}) as Dictionary).duplicate(true)

func facilities_for_room(room_id: String) -> Array:
	var out: Array = []
	for item in content_layer().get("facilities", []):
		if str((item as Dictionary).get("room_id", "")) == room_id:
			out.append((item as Dictionary).duplicate(true))
	return out

func search_points_for_room(room_id: String) -> Array:
	var out: Array = []
	for item in content_layer().get("search_points", []):
		if str((item as Dictionary).get("room_id", "")) == room_id:
			out.append((item as Dictionary).duplicate(true))
	return out

## 在同房内选择离 manifest 锚点最近的可走格，绝不吸到墙外或其他房间。
func content_target(room_id: String, position: Array) -> Vector2:
	var room := _room_virtual(room_id)
	if not organic or position.size() != 2 or room.is_empty():
		return Vector2.INF
	var origin := Vector2(float(position[0]), float(position[1]))
	if int(room.get("floor", 1)) == 2:
		var shift: Array = manifest.get("f2_shift_cells", [0, 200])
		origin += F2_OFF - Vector2(float(shift[0]), float(shift[1])) * float(manifest.get("cell_m", CELL))
	var best := Vector2.INF
	var distance := INF
	for cell_id in room.get("cells_v", []):
		var p := _cell_world(cell_id)
		var d := p.distance_squared_to(origin)
		if d < distance and walkable(p):
			best = p
			distance = d
	return best

func setup(game_seed: int) -> bool:
	# 优先 v5（完全有机边界 + 人流定宽走廊）；不通过再退 v4（矩形贴附）
	if _try_organic(game_seed):
		return true
	return _try_rect(game_seed)

## v5：有机细胞布局。房间/走廊都是细胞集合，网格直接按细胞铺。
func _try_organic(game_seed: int) -> bool:
	var gen = GEN.new()
	var val = VAL.new()
	for attempt in range(12):
		var sd := game_seed + attempt * 977
		var m: Dictionary = gen.generate_versioned(sd)
		var diags: Array = val.validate(m)
		if diags.is_empty():
			manifest = m
			seed_used = sd
			_val = val
			organic = true
			_build_cells()
			_build_cell_grid()
			ready_ok = true
			return true
	manifest = {}
	return false

func _build_cells() -> void:
	rooms_virtual = []
	_cell_zone = {}
	_cell_floor = {}
	var cell_m := float(manifest.get("cell_m", 0.5))
	var f2s: Array = manifest.get("f2_shift_cells", [0, 200])
	var f2_shift := Vector2i(int(f2s[0]), int(f2s[1]))
	var f2_off_cells := Vector2i(int(round(F2_OFF.x / cell_m)), 0)
	for r in manifest.get("rooms", []):
		var rd: Dictionary = r
		var id := str(rd.get("id", ""))
		var floor_i := int(rd.get("floor", 1))
		var zone := _zone_for_archetype(str(rd.get("archetype", "")), floor_i)
		var cells_v: Array = []
		var lo := Vector2i(99999, 99999)
		var hi := Vector2i(-99999, -99999)
		for c in rd.get("cells", []):
			var cc := Vector2i(int(c[0]), int(c[1]))
			var vc: Vector2i
			if floor_i == 2:
				vc = cc - f2_shift + f2_off_cells
			else:
				vc = cc
			cells_v.append(vc)
			_cell_zone[vc] = zone
			_cell_floor[vc] = floor_i
			lo = Vector2i(mini(lo.x, vc.x), mini(lo.y, vc.y))
			hi = Vector2i(maxi(hi.x, vc.x), maxi(hi.y, vc.y))
		if cells_v.is_empty():
			continue
		rooms_virtual.append({"id": id, "cells_v": cells_v, "floor": floor_i, "zone": zone,
			"privacy": str(rd.get("privacy", "public")), "label": str(rd.get("label", "")),
			"archetype": str(rd.get("archetype", "")),
			"rect_v": Rect2(Vector2(lo) * cell_m,
				Vector2(hi - lo + Vector2i.ONE) * cell_m)})
	# 走廊细胞：同样按层平移
	_corridor_cells = {}
	for fc in manifest.get("free_cells", []):
		var cc2 := Vector2i(int(fc[0]), int(fc[1]))
		var vc2 := cc2 if cc2.y < f2_shift.y / 2 else (cc2 - f2_shift + f2_off_cells)
		_corridor_cells[vc2] = true
		_cell_floor[vc2] = 2 if cc2.y >= f2_shift.y / 2 else 1
	# 楼梯桥：两层 portal 之间的可走连接由虚拟平面的走廊 + 此处桥接格完成
	stairs_v = []
	for s in manifest.get("stairs", []):
		var sd2: Dictionary = s
		var p1 := Vector2.ZERO
		var p2v := Vector2.ZERO
		for portal in sd2.get("portals", []):
			var pd2: Dictionary = portal
			var pcells: Array = pd2.get("cells", [])
			if pcells.is_empty():
				continue
			var pc := Vector2i(int(pcells[0][0]), int(pcells[0][1]))
			var vc3: Vector2i
			if int(pd2.get("floor", 0)) == 1:
				vc3 = pc
			else:
				vc3 = pc - f2_shift + f2_off_cells
			var wp := (Vector2(vc3) + Vector2.ONE * 0.5) * cell_m
			if int(pd2.get("floor", 0)) == 1:
				p1 = wp
			else:
				p2v = wp
		if p1 != Vector2.ZERO and p2v != Vector2.ZERO:
			stairs_v.append({"p1": p1, "p2v": p2v})
			var sid := str(sd2.get("id", ""))
			_stair_pts.append({"id": sid, "floor": 1, "pos": p1, "partner": p2v,
				"partner_floor": 2})
			_stair_pts.append({"id": sid, "floor": 2, "pos": p2v, "partner": p1,
				"partner_floor": 1})

func _build_cell_grid() -> void:
	var cell_m := float(manifest.get("cell_m", 0.5))
	var lo := Vector2i(99999, 99999)
	var hi := Vector2i(-99999, -99999)
	for rv in rooms_virtual:
		for c in (rv.cells_v as Array):
			var cc: Vector2i = c
			lo = Vector2i(mini(lo.x, cc.x), mini(lo.y, cc.y))
			hi = Vector2i(maxi(hi.x, cc.x), maxi(hi.y, cc.y))
	for c in _corridor_cells.keys():
		var cc2: Vector2i = c
		lo = Vector2i(mini(lo.x, cc2.x), mini(lo.y, cc2.y))
		hi = Vector2i(maxi(hi.x, cc2.x), maxi(hi.y, cc2.y))
	lo -= Vector2i(3, 3)
	hi += Vector2i(3, 3)
	grid = AStarGrid2D.new()
	grid.region = Rect2i(Vector2i.ZERO, hi - lo + Vector2i.ONE)
	grid.cell_size = Vector2.ONE * cell_m
	grid.offset = Vector2(lo) * cell_m + Vector2.ONE * (cell_m * 0.5)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	grid.fill_solid_region(grid.region, true)
	_cell_min = lo
	# 房间地板
	for rv in rooms_virtual:
		for c in (rv.cells_v as Array):
			_set_open(c)
	# 走廊
	for c in _corridor_cells.keys():
		_set_open(c)
	# 家具：矮件不挡路，高件挡
	for ob in manifest.get("obstacles", []):
		var od: Dictionary = ob
		if float(od.get("h_m", 0.8)) <= 0.55:
			continue
		var orr: Rect2 = _val.as_rect(od.get("rect", []))
		var floor_i := int(od.get("floor", 1))
		var f2s: Array = manifest.get("f2_shift_cells", [0, 200])
		if floor_i == 2:
			orr = Rect2(orr.position - Vector2(float(f2s[0]), float(f2s[1])) * cell_m + F2_OFF, orr.size)
		_fill_rect_solid(orr.grow(cell_m * 0.4))
	# 楼梯桥：一层的 portal 与二层的 portal 在虚拟平面上用 L 形通道接通，
	# 让 2D 寻路能"上楼"（渲染层再按 world_of 映射回真实叠层）
	for st in stairs_v:
		_paint_cell_bridge(st.p1, st.p2v)
	# 走廊与房间地板永远可走：家具只在房间内部的其余格挡路，
	# 不能因为摆放凑巧把唯一的通道掐断（实测：单格宽走廊被家具 grow 吃掉）。
	for rv in rooms_virtual:
		for c in (rv.cells_v as Array):
			_set_open(c)
	for c in _corridor_cells.keys():
		_set_open(c)
	for st in stairs_v:
		_paint_cell_bridge(st.p1, st.p2v)

func _set_open(cell_v: Vector2i) -> void:
	var id := Vector2i(cell_v - _cell_min)
	if grid.is_in_boundsv(id):
		grid.set_point_solid(id, false)

## 在虚拟细胞空间铺一条 L 形通道（楼梯桥），宽 1.0m ≈ 2 格
func _paint_cell_bridge(a: Vector2, b: Vector2) -> void:
	var cell_m := float(manifest.get("cell_m", 0.5))
	var ca := _cell_of(a)
	var cb := _cell_of(b)
	var mid := Vector2i(cb.x, ca.y)
	for seg in [[ca, mid], [mid, cb]]:
		var p0: Vector2i = seg[0]
		var p1: Vector2i = seg[1]
		var steps := maxi(absi(p1.x - p0.x), absi(p1.y - p0.y))
		for i in range(steps + 1):
			var t := 0.0 if steps == 0 else float(i) / float(steps)
			var c := Vector2i(roundi(lerpf(float(p0.x), float(p1.x), t)),
				roundi(lerpf(float(p0.y), float(p1.y), t)))
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var q := c + Vector2i(dx, dy)
					_set_open(q)
					_bridge_cells[q] = true

func _fill_rect_solid(area: Rect2) -> void:
	var cell_m := float(manifest.get("cell_m", 0.5))
	var base := grid.offset - Vector2.ONE * (cell_m * 0.5)
	var first := Vector2i(int(floor((area.position.x - base.x) / cell_m)),
		int(floor((area.position.y - base.y) / cell_m)))
	var last := Vector2i(int(ceil((area.end.x - base.x) / cell_m)),
		int(ceil((area.end.y - base.y) / cell_m)))
	for gy in range(first.y, last.y + 1):
		for gx in range(first.x, last.x + 1):
			var id := Vector2i(gx, gy)
			if grid.is_in_boundsv(id):
				grid.set_point_solid(id, true)

## v4 回退：矩形贴附生长
func _try_rect(game_seed: int) -> bool:
	organic = false
	_val = VAL_V4.new()
	var gen = GEN_V4.new()
	for attempt in range(16):
		var sd := game_seed + attempt * 1013
		var m: Dictionary = gen.generate_versioned(sd)
		var diags: Array = _val.validate(m)
		if diags.is_empty():
			manifest = m
			seed_used = sd
			_build_virtual()
			_build_grid()
			ready_ok = true
			return true
	manifest = {}
	push_warning("pcg_habitat: no clean layout in 16 seeds")
	return false

func _build_virtual() -> void:
	rooms_virtual = []
	_room_by_id = {}
	var rooms: Array = manifest.get("rooms", [])
	for r in rooms:
		var rd: Dictionary = r
		var id := str(rd.get("id", ""))
		_room_by_id[id] = rd
		var rect: Rect2 = _val.as_rect(rd.get("rect", []))
		var floor_i := int(rd.get("floor", 1))
		var zone := _zone_for_archetype(str(rd.get("archetype", "")), floor_i)
		var rect_v := rect if floor_i == 1 else Rect2(rect.position + F2_OFF, rect.size)
		rooms_virtual.append({"id": id, "rect_v": rect_v, "floor": floor_i, "zone": zone,
			"privacy": str(rd.get("privacy", "public")), "label": str(rd.get("label", "")),
			"archetype": str(rd.get("archetype", ""))})
	stairs_v = []
	for s in manifest.get("stairs", []):
		var sd: Dictionary = s
		var p1 := Vector2.ZERO
		var p2v := Vector2.ZERO
		for portal in sd.get("portals", []):
			var pd: Dictionary = portal
			var pr: Rect2 = _val.as_rect(pd.get("rect", []))
			if int(pd.get("floor", 0)) == 1:
				p1 = pr.get_center()
			else:
				p2v = pr.get_center() + F2_OFF
		if p1 != Vector2.ZERO and p2v != Vector2.ZERO:
			stairs_v.append({"p1": p1, "p2v": p2v})

func _zone_for_archetype(arch: String, floor_i: int) -> int:
	if arch == "bedroom" or arch == "unit_hall_1" or arch == "unit_hall_2":
		return 0 if arch == "bedroom" else 5
	if floor_i == 2:
		return 0
	for z in range(ZONE_ARCHETYPES.size()):
		if ZONE_ARCHETYPES[z].has(arch):
			return z
	return 5

func _build_grid() -> void:
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for rv in rooms_virtual:
		var r: Rect2 = rv.rect_v
		lo = Vector2(minf(lo.x, r.position.x), minf(lo.y, r.position.y))
		hi = Vector2(maxf(hi.x, r.end.x), maxf(hi.y, r.end.y))
	lo -= Vector2(1.5, 1.5)
	hi += Vector2(1.5, 1.5)
	grid = AStarGrid2D.new()
	grid.region = Rect2i(Vector2i.ZERO,
		Vector2i(ceili((hi.x - lo.x) / CELL), ceili((hi.y - lo.y) / CELL)))
	grid.cell_size = Vector2.ONE * CELL
	grid.offset = lo + Vector2.ONE * (CELL * 0.5)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	grid.fill_solid_region(grid.region, true)
	# 房间地板
	for rv in rooms_virtual:
		_paint_open(Rect2(rv.rect_v.position + Vector2.ONE * 0.25, rv.rect_v.size - Vector2.ONE * 0.5))
	# 门（v4 的 door.rect 就是净空）
	for d in manifest.get("doors", []):
		var dd: Dictionary = d
		var dr: Rect2 = _val.as_rect(dd.get("rect", []))
		if int(dd.get("floor", 1)) == 2:
			dr = Rect2(dr.position + F2_OFF, dr.size)
		_paint_open(dr)
	# 楼梯桥：portal1 → portal2v 的 L 形可走带（宽 1.0m）
	for st in stairs_v:
		_paint_bridge(st.p1, st.p2v)
	# 家具障碍
	for ob in manifest.get("obstacles", []):
		var od: Dictionary = ob
		var orr: Rect2 = _val.as_rect(od.get("rect", []))
		if int(od.get("floor", 1)) == 2:
			orr = Rect2(orr.position + F2_OFF, orr.size)
		# 矮件（床/桌/凳/垫 ≤0.55m）演员可以踩过去：不堵动线，只高件挡路
		if float(od.get("h_m", 0.8)) <= 0.55:
			continue
		_paint_solid(orr.grow(0.2))
	# 家具永远堵不住门洞与楼梯口：这些格最后强制打开
	# （障碍 grow 后可能与门净空边缘相碰；v4 验证器保证中心不压门，这里兜住边界）
	for d in manifest.get("doors", []):
		var dd: Dictionary = d
		var dr2: Rect2 = _val.as_rect(dd.get("rect", []))
		if int(dd.get("floor", 1)) == 2:
			dr2 = Rect2(dr2.position + F2_OFF, dr2.size)
		_paint_open(dr2)
	for st in stairs_v:
		_paint_open(Rect2(st.p1 - Vector2.ONE * 0.4, Vector2.ONE * 0.8))
		_paint_open(Rect2(st.p2v - Vector2.ONE * 0.4, Vector2.ONE * 0.8))

func _paint_open(area: Rect2) -> void:
	_fill(area, false)

func _paint_solid(area: Rect2) -> void:
	_fill(area, true)

func _fill(area: Rect2, solid: bool) -> void:
	if area.size.x <= 0.0 or area.size.y <= 0.0:
		return
	var first := Vector2i(floori((area.position.x - grid.offset.x) / CELL),
		floori((area.position.y - grid.offset.y) / CELL))
	var last := Vector2i(ceili((area.end.x - grid.offset.x) / CELL),
		ceili((area.end.y - grid.offset.y) / CELL))
	var clipped := Rect2i(first, last - first).intersection(grid.region)
	if clipped.size.x > 0 and clipped.size.y > 0:
		grid.fill_solid_region(clipped, solid)

func _paint_bridge(a: Vector2, b: Vector2) -> void:
	# L 形：先走 x 再走 z，带宽 1.0m；中段整体在两层虚拟平面之间
	var mid := Vector2(b.x, a.y)
	_paint_corridor(a, mid)
	_paint_corridor(mid, b)

func _paint_corridor(from: Vector2, to: Vector2) -> void:
	var steps := maxi(2, int(from.distance_to(to) / (CELL * 0.5)))
	for i in range(steps + 1):
		var p := from.lerp(to, float(i) / float(steps))
		_paint_open(Rect2(p - Vector2.ONE * 0.5, Vector2.ONE * 1.0))

# ─────────────────── habitat_layout 兼容接口 ───────────────────

func cell(p: Vector2) -> Vector2i:
	var v := (p - grid.offset) / CELL
	return Vector2i(clampi(roundi(v.x), 0, grid.region.size.x - 1),
		clampi(roundi(v.y), 0, grid.region.size.y - 1))

func walkable(p: Vector2) -> bool:
	var c := cell(p)
	if not grid.is_in_boundsv(c):
		return false
	if not grid.is_point_solid(c):
		return true
	# 与 habitat_layout.walkable 同语义：允许贴墙/门洞的"近邻"算作可走
	# （grid 按 0.5m 格 + agent 内缩，演员停靠点可能落在墙边半格内）
	for radius in range(1, 3):
		for dx in range(-radius, radius + 1):
			for dy in range(-radius, radius + 1):
				if maxi(absi(dx), absi(dy)) != radius:
					continue
				var q := c + Vector2i(dx, dy)
				if grid.is_in_boundsv(q) and not grid.is_point_solid(q):
					return true
	return false

func nearest(p: Vector2) -> Vector2:
	var id := cell(p)
	if grid.is_in_boundsv(id) and not grid.is_point_solid(id):
		return grid.get_point_position(id)
	for radius in range(1, 40):
		for x in range(-radius, radius + 1):
			for y in range(-radius, radius + 1):
				var q := id + Vector2i(x, y)
				if grid.is_in_boundsv(q) and not grid.is_point_solid(q):
					return grid.get_point_position(q)
	return Vector2(0, 0)

## 最近的可行走细胞（直接返回 id，避免"位置→id"往返取整导致偶发落进实心格）
func nearest_cell(p: Vector2) -> Vector2i:
	var id := cell(p)
	if grid.is_in_boundsv(id) and not grid.is_point_solid(id):
		return id
	for radius in range(1, 48):
		for x in range(-radius, radius + 1):
			for y in range(-radius, radius + 1):
				if maxi(absi(x), absi(y)) != radius:
					continue
				var q := id + Vector2i(x, y)
				if grid.is_in_boundsv(q) and not grid.is_point_solid(q):
					return q
	return Vector2i(-1, -1)

## 楼梯查询：返回离 p 最近的楼梯口（含另一层落点），供"交互后上下层"使用
func stair_at(p: Vector2, radius := 2.2) -> Dictionary:
	var best: Dictionary = {}
	var best_d := radius
	for sp in _stair_pts:
		var sd: Dictionary = sp
		var dd := (sd["pos"] as Vector2).distance_to(p)
		if dd < best_d:
			best_d = dd
			best = sd.duplicate()
			best["distance"] = dd
	return best

## 跨层寻路必须经过楼梯：起点/终点不同层时，路径里必须出现楼梯口细胞
func set_room_locked(room_id: String, locked: bool) -> void:
	if locked:
		locked_rooms[room_id] = true
	else:
		locked_rooms.erase(room_id)

func is_room_locked(room_id: String) -> bool:
	return locked_rooms.has(room_id)

func room_at(p: Vector2) -> Dictionary:
	if organic:
		var cell_id := _cell_of(p)
		for rv in rooms_virtual:
			if (rv.get("cells_v", []) as Array).has(cell_id):
				return rv
	else:
		for rv in rooms_virtual:
			if (rv.rect_v as Rect2).has_point(p):
				return rv
	return {}

func _lock_room_cells_for_path() -> Dictionary:
	var previous: Dictionary = {}
	for rid in locked_rooms:
		var room: Dictionary = _room_virtual(str(rid))
		if room.is_empty():
			continue
		var cells: Array = []
		if organic:
			cells = room.get("cells_v", [])
		else:
			var rect: Rect2 = room.get("rect_v", Rect2())
			var min_cell := cell(rect.position)
			var max_cell := cell(rect.end - Vector2.ONE * 0.01)
			for yy in range(min_cell.y, max_cell.y + 1):
				for xx in range(min_cell.x, max_cell.x + 1):
					cells.append(Vector2i(xx, yy))
		for raw_cell in cells:
			var cell: Vector2i = raw_cell if raw_cell is Vector2i else Vector2i(int(raw_cell[0]), int(raw_cell[1]))
			var grid_id := Vector2i(cell - _cell_min) if organic else Vector2i(cell)
			if not grid.is_in_boundsv(grid_id):
				continue
			if not previous.has(grid_id):
				previous[grid_id] = grid.is_point_solid(grid_id)
			grid.set_point_solid(grid_id, true)
	return previous

func _restore_path_cells(previous: Dictionary) -> void:
	for grid_id in previous:
		grid.set_point_solid(grid_id, bool(previous[grid_id]))

func path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var from_room: Dictionary = room_at(from)
	var to_room: Dictionary = room_at(to)
	var from_id := str(from_room.get("id", ""))
	var to_id := str(to_room.get("id", ""))
	if from_id != to_id and (locked_rooms.has(from_id) or locked_rooms.has(to_id)):
		return PackedVector2Array()
	var c0 := nearest_cell(from)
	var c1 := nearest_cell(to)
	if c0.x < 0 or c1.x < 0:
		return PackedVector2Array()
	var previous := _lock_room_cells_for_path()
	var out := grid.get_point_path(c0, c1) if c0 != c1 else PackedVector2Array([grid.get_point_position(c0)])
	_restore_path_cells(previous)
	if from_id != to_id and not out.is_empty():
		for point in out:
			var crossed_room: Dictionary = room_at(Vector2(point.x, point.y))
			var crossed_id := str(crossed_room.get("id", ""))
			if locked_rooms.has(crossed_id):
				return PackedVector2Array()
	if floor_of(from) != floor_of(to) and not _crosses_stair(out):
		return PackedVector2Array()
	return out

## 路径是否经过楼梯桥（跨层联通的唯一合法通道）
func _crosses_stair(pts: PackedVector2Array) -> bool:
	for q in pts:
		if _bridge_cells.has(_cell_of(Vector2(q.x, q.y))):
			return true
	return false

func station_candidates(key: String) -> Array:
	var station: Dictionary = STATIONS.get(key, STATIONS.social)
	var wants: Array = STATION_ROOM.get(key, ZONE_ARCHETYPES[int(station.zone)])
	var out: Array = []
	for room in rooms_virtual:
		if str(room.get("archetype", "")) not in wants or locked_rooms.has(str(room.get("id", ""))):
			continue
		var target := Vector2.INF
		if organic:
			var cells: Array = room.get("cells_v", [])
			var center: Vector2 = (room.get("rect_v", Rect2()) as Rect2).get_center()
			var best := INF
			for raw in cells:
				var p := _cell_world(raw)
				var d := p.distance_squared_to(center)
				if d < best and walkable(p):target=p;best=d
		else:
			target=nearest((room.get("rect_v", Rect2()) as Rect2).get_center())
		if target.is_finite():out.append({"room_id":str(room.id),"position":target,"floor":int(room.floor)})
	if out.is_empty():
		var fallback: Vector2 = station(key)
		if walkable(fallback) and not is_room_locked(str(room_at(fallback).get("id", ""))):
			out.append({"room_id":str(room_at(fallback).get("id", "")),"position":fallback,"floor":floor_of(fallback)})
	return out

func station(key: String) -> Vector2:
	var s: Dictionary = STATIONS.get(key, STATIONS.social)
	var want: Array = STATION_ROOM.get(key, ZONE_ARCHETYPES[int(s.zone)])
	var room := _first_room(want, int(s.zone))
	if room.is_empty():
		return nearest(_zone_center(int(s.zone)))
	var h := int(hash(key))
	if organic:
		var cells: Array = room.cells_v
		var pick: Vector2i = cells[absi(h) % cells.size()]
		return nearest(_cell_world(pick))
	var rect: Rect2 = room.rect_v
	# 岗位点：房中心偏一个确定性小量，多个岗位不重叠
	var ox := (float(h % 7) - 3.0) * 0.35
	var oz := (float((h / 7) % 7) - 3.0) * 0.35
	return nearest(rect.get_center() + Vector2(ox, oz))

func _first_room(archetypes: Array, zone: int) -> Dictionary:
	for want in archetypes:
		for rv in rooms_virtual:
			if str(rv.archetype) == str(want):
				return rv
	for rv in rooms_virtual:
		if int(rv.zone) == zone:
			return rv
	return {}

func zone_at(p: Vector2) -> int:
	if organic:
		var cv := _cell_of(p)
		return int(_cell_zone.get(cv, -1))
	for rv in rooms_virtual:
		if (rv.rect_v as Rect2).has_point(p):
			return int(rv.zone)
	return -1

## 世界坐标 → 虚拟细胞（有机模式）
func _cell_of(p: Vector2) -> Vector2i:
	var cell_m := float(manifest.get("cell_m", 0.5))
	return Vector2i(int(floor(p.x / cell_m)), int(floor(p.y / cell_m)))

func _cell_world(c: Vector2i) -> Vector2:
	var cell_m := float(manifest.get("cell_m", 0.5))
	return (Vector2(c) + Vector2.ONE * 0.5) * cell_m

func zone_center(zone: int) -> Vector2:
	return _zone_center(zone)

func _zone_center(zone: int) -> Vector2:
	var acc := Vector2.ZERO
	var n := 0
	for rv in rooms_virtual:
		if int(rv.zone) == zone:
			acc += (rv.rect_v as Rect2).get_center()
			n += 1
	if n == 0:
		return Vector2(0, 0)
	return nearest(acc / float(n))

func safe_points(zone: int) -> Array:
	var result: Array = []
	for rv in rooms_virtual:
		if int(rv.zone) != zone:
			continue
		if organic:
			var cv: Array = rv.cells_v
			for k in [0, cv.size() / 3, cv.size() * 2 / 3, cv.size() - 1]:
				var p2 := nearest(_cell_world(cv[int(k)]))
				if zone_at(p2) == zone:
					result.append(p2)
			continue
		var rect: Rect2 = rv.rect_v
		for f in [Vector2(0.3, 0.3), Vector2(0.7, 0.3), Vector2(0.3, 0.7), Vector2(0.7, 0.7), Vector2(0.5, 0.5)]:
			var p := nearest(rect.position + rect.size * f)
			if zone_at(p) == zone:
				result.append(p)
	if result.is_empty():
		result.append(_zone_center(zone))
	return result

func start_position(index: int) -> Vector2:
	var anchors: Array = manifest.get("spawn_anchors", [])
	if anchors.is_empty():
		return _zone_center(5)
	var a: Dictionary = anchors[index % anchors.size()]
	var room := _room_virtual(str(a.get("room_id", "")))
	if room.is_empty():
		return _zone_center(5)
	if organic:
		var cells: Array = room.cells_v
		return nearest(_cell_world(cells[absi(index) % cells.size()]))
	return nearest((room.rect_v as Rect2).get_center()
		+ Vector2(float(index % 3) - 1.0, float((index / 3) % 2) - 0.5))

func _room_virtual(id: String) -> Dictionary:
	for rv in rooms_virtual:
		if str(rv.id) == id:
			return rv
	return {}

# ─────────────────── 渲染层映射 ───────────────────

## 虚拟平面坐标 → 世界坐标（真实两层）
func _bridge_world(p: Vector2) -> Dictionary:
	for stair in stairs_v:
		var a: Vector2 = stair.get("p1", Vector2.ZERO)
		var b: Vector2 = stair.get("p2v", Vector2.ZERO)
		var mid := Vector2(b.x, a.y)
		var candidates := [[a, mid, 0.0, 0.5], [mid, b, 0.5, 1.0]]
		for segment in candidates:
			var s0: Vector2 = segment[0]
			var s1: Vector2 = segment[1]
			var delta := s1 - s0
			var denom := maxf(delta.length_squared(), 0.0001)
			var t := clampf((p - s0).dot(delta) / denom, 0.0, 1.0)
			var closest := s0.lerp(s1, t)
			if p.distance_to(closest) <= 0.75:
				var global_t := lerpf(float(segment[2]), float(segment[3]), t)
				var lower := a
				var upper := b - F2_OFF
				var real := lower.lerp(upper, global_t)
				return {"hit": true, "t": global_t, "pos": Vector3(real.x, FLOOR_H * global_t, real.y), "floor": 2 if global_t > 0.92 else 1}
	return {"hit": false}

func world_of(p: Vector2) -> Dictionary:
	var bridge := _bridge_world(p)
	if bool(bridge.get("hit", false)):
		return {"pos": bridge.pos, "floor": int(bridge.floor), "bridge_t": float(bridge.t)}
	var floor_i := floor_of(p)
	var real := p - F2_OFF if floor_i == 2 else p
	return {"pos": Vector3(real.x, FLOOR_H if floor_i == 2 else 0.0, real.y), "floor": floor_i}

func floor_of(p: Vector2) -> int:
	var bridge := _bridge_world(p)
	if bool(bridge.get("hit", false)):
		return int(bridge.get("floor", 1))
	if organic:
		var floor_value := int(_cell_floor.get(_cell_of(p), 0))
		if floor_value > 0:
			return floor_value
	var room: Dictionary = room_at(p)
	if not room.is_empty():
		return int(room.get("floor", 1))
	# 只作为走廊边界兜底，不作为房间内坐标判定。
	return 2 if p.x >= F2_OFF.x else 1

## 建筑真实范围（按一层室内细胞算，供相机与地面基座取景）
func building_bounds() -> Rect2:
	var cell_m := float(manifest.get("cell_m", 0.5))
	var f2s: Array = manifest.get("f2_shift_cells", [0, 200])
	var f2y := int(f2s[1])
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	var seen := false
	for c in manifest.get("interior_cells", []):
		var cc := Vector2i(int(c[0]), int(c[1]))
		if cc.y >= f2y / 2:
			continue
		seen = true
		lo = Vector2(minf(lo.x, float(cc.x)), minf(lo.y, float(cc.y)))
		hi = Vector2(maxf(hi.x, float(cc.x)), maxf(hi.y, float(cc.y)))
	if not seen:
		for rv in rooms_virtual:
			var r: Rect2 = rv.rect_v
			lo = Vector2(minf(lo.x, r.position.x), minf(lo.y, r.position.y))
			hi = Vector2(maxf(hi.x, r.end.x), maxf(hi.y, r.end.y))
		return Rect2(lo, hi - lo)
	return Rect2(lo * cell_m, (hi - lo + Vector2.ONE) * cell_m)

## 室内细胞数（验证"纯室内"的规模）
func interior_count() -> int:
	return (manifest.get("interior_cells", []) as Array).size()

func wall_height() -> float:
	return 2.4
