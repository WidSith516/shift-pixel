extends "res://building_room_graph.gd"
## room-graph-v5.0 — **完全有机边界** + **按人流动态定宽**（用户 2026-11-12 确认）。
##
## 与 v4（矩形贴附生长）的根本区别：
##   - 房间不再是矩形，而是 0.5m 细胞团：从核心格向外随机生长，
##     边长、缺口、凸出全由种子决定 → L 形、梳形、指形、锯齿边都自然出现。
##   - **房间之间不再直接门对门**：每间房按"预期人流"预留一圈净空（margin），
##     净空彼此相接形成走廊；人流大的房（中庭/餐厨/机房）净空更宽，
##     偏僻私室更窄——走廊宽度就这样由人流决定，形成宽-窄-宽的呼吸节奏。
##   - 剩余的自由细胞 = 走廊/道路本身；口袋（被房间包围的小空洞）会被
##     回吸进房间，保证走廊是连通的整体。
##
## 数据契约仍兼容 building_room_graph：rooms/doors/obstacles/stairs/hotspots，
## 额外提供 cells（房间细胞）与 door cells（门细胞），网格层直接按细胞铺。

const GENERATOR_VERSION := "room-graph-v5.0"
const CELL := CELL_M            # 0.5 m
const TIER_AREA := {"large": [55, 85], "medium": [24, 38], "small": [11, 17]}
const MAX_EXTENT := {"large": 11, "medium": 8, "small": 6}

## 人流权重：越公共越宽（决定 margin 与门宽）
const TRAFFIC := {
	"common_court": 1.0, "dining_kitchen": 0.95, "unit_hall_1": 0.8, "unit_hall_2": 0.8,
	"lounge": 0.7, "maker": 0.7, "reading": 0.55, "movement": 0.6, "maintenance": 0.5,
	"storage": 0.35, "archive": 0.4, "display": 0.45,
	"interview_a": 0.3, "interview_b": 0.3, "bedroom": 0.22,
}
const FLOOR1_SPECS := [
	{"id": "common_court", "tier": "large", "privacy": "public"},
	{"id": "dining_kitchen", "tier": "large", "privacy": "public"},
	{"id": "lounge", "tier": "medium", "privacy": "public"},
	{"id": "reading", "tier": "medium", "privacy": "public"},
	{"id": "maker", "tier": "medium", "privacy": "public"},
	{"id": "movement", "tier": "medium", "privacy": "public"},
	{"id": "maintenance", "tier": "medium", "privacy": "permission"},
	{"id": "interview_a", "tier": "small", "privacy": "permission"},
	{"id": "interview_b", "tier": "small", "privacy": "permission"},
	{"id": "archive", "tier": "small", "privacy": "permission"},
	{"id": "display", "tier": "small", "privacy": "permission"},
	{"id": "storage", "tier": "small", "privacy": "permission"},
]
const KIND_H := {
	"bed": 0.42, "pillow": 0.24, "locker": 1.25, "table": 0.74, "bench": 0.44,
	"chair": 0.5, "shelf": 1.45, "counter": 0.92, "sink": 0.85, "partition": 1.15,
	"column": 2.4, "plant": 0.75, "machine": 1.35, "panel": 1.1, "desk": 0.74,
	"pedestal": 0.95, "crate": 0.6, "bin": 0.55, "rack": 1.1, "board": 1.6,
	"stool": 0.4, "sofa": 0.55, "coffee": 0.38, "cot": 0.45, "mat": 0.05,
}
## 构型表（与 v4 共用语义）：[kind, rel_x, rel_y, w, d]
const FURNITURE := {
	"bedroom": [["bed", 0.34, 0.2, 1.9, 0.95], ["pillow", 0.16, 0.18, 0.45, 0.5],
		["locker", 0.86, 0.14, 0.5, 0.5], ["stool", 0.68, 0.8, 0.45, 0.45]],
	"unit_hall_1": [["bench", 0.5, 0.84, 1.4, 0.45], ["rack", 0.14, 0.45, 0.45, 1.2],
		["plant", 0.86, 0.14, 0.45, 0.45]],
	"unit_hall_2": [["bench", 0.5, 0.84, 1.4, 0.45], ["rack", 0.86, 0.45, 0.45, 1.2],
		["plant", 0.14, 0.14, 0.45, 0.45]],
	"common_court": [["table", 0.32, 0.34, 1.8, 0.9], ["bench", 0.32, 0.55, 1.6, 0.4],
		["table", 0.7, 0.68, 1.8, 0.9], ["bench", 0.7, 0.47, 1.6, 0.4],
		["column", 0.2, 0.2, 0.4, 0.4], ["column", 0.8, 0.2, 0.4, 0.4],
		["column", 0.2, 0.8, 0.4, 0.4], ["column", 0.8, 0.8, 0.4, 0.4],
		["plant", 0.5, 0.12, 0.5, 0.5]],
	"dining_kitchen": [["counter", 0.18, 0.22, 2.6, 0.7], ["sink", 0.18, 0.5, 0.8, 0.7],
		["table", 0.66, 0.32, 1.6, 0.9], ["bench", 0.66, 0.53, 1.4, 0.4],
		["table", 0.66, 0.76, 1.6, 0.9], ["crate", 0.9, 0.88, 0.6, 0.6]],
	"lounge": [["sofa", 0.3, 0.74, 1.8, 0.7], ["sofa", 0.7, 0.86, 0.7, 1.4],
		["coffee", 0.46, 0.55, 0.9, 0.6], ["plant", 0.86, 0.14, 0.5, 0.5],
		["board", 0.5, 0.1, 1.6, 0.16]],
	"reading": [["shelf", 0.24, 0.14, 1.6, 0.4], ["shelf", 0.64, 0.14, 1.6, 0.4],
		["shelf", 0.88, 0.52, 0.4, 1.4], ["chair", 0.3, 0.78, 0.7, 0.7],
		["stool", 0.56, 0.72, 0.45, 0.45]],
	"maker": [["table", 0.5, 0.3, 2.2, 0.7], ["rack", 0.16, 0.1, 1.2, 0.3],
		["bin", 0.82, 0.66, 0.6, 0.6], ["bin", 0.36, 0.78, 0.6, 0.6],
		["stool", 0.6, 0.55, 0.45, 0.45]],
	"movement": [["rack", 0.88, 0.16, 0.4, 1.2], ["stool", 0.14, 0.84, 0.45, 0.45],
		["bench", 0.5, 0.14, 1.4, 0.45]],
	"maintenance": [["machine", 0.32, 0.3, 1.5, 1.1], ["panel", 0.74, 0.12, 1.4, 0.25],
		["crate", 0.82, 0.72, 0.6, 0.6], ["sink", 0.14, 0.82, 0.6, 0.6]],
	"storage": [["shelf", 0.24, 0.32, 0.5, 1.6], ["shelf", 0.24, 0.72, 0.5, 1.6],
		["shelf", 0.6, 0.5, 0.5, 1.6], ["crate", 0.86, 0.82, 0.6, 0.6]],
	"interview_a": [["desk", 0.5, 0.34, 1.4, 0.7], ["chair", 0.5, 0.62, 0.45, 0.45],
		["chair", 0.3, 0.72, 0.45, 0.45], ["pedestal", 0.86, 0.16, 0.4, 0.4]],
	"interview_b": [["desk", 0.5, 0.36, 1.4, 0.7], ["chair", 0.68, 0.66, 0.45, 0.45],
		["cot", 0.22, 0.74, 0.8, 1.9], ["pedestal", 0.86, 0.14, 0.4, 0.4]],
	"archive": [["desk", 0.44, 0.62, 1.4, 0.7], ["shelf", 0.76, 0.2, 1.4, 0.4],
		["chair", 0.26, 0.82, 0.45, 0.45], ["bin", 0.86, 0.75, 0.5, 0.5]],
	"display": [["pedestal", 0.32, 0.32, 0.5, 0.5], ["pedestal", 0.64, 0.62, 0.5, 0.5],
		["board", 0.5, 0.12, 2.0, 0.18], ["bench", 0.8, 0.82, 1.2, 0.4]],
}
const RUGS := {
	"lounge": [0.46, 0.66, 2.2, 1.6], "common_court": [0.5, 0.5, 3.0, 2.4],
	"reading": [0.42, 0.74, 1.8, 1.2], "bedroom": [0.56, 0.5, 1.5, 1.1],
	"display": [0.5, 0.5, 2.2, 1.8],
}

## 二层整体的细胞坐标偏移（y 方向）；消费方按它把二层坐标还原回本层局部坐标
const F2_SHIFT := Vector2i(0, 200)

var rng := RandomNumberGenerator.new()
var graph: Dictionary = {}
var _rooms: Array = []
var _doors: Array = []
var _obstacles: Array = []
var _decor: Array = []
var _hotspots: Array = []
var _stairs: Array = []
var _owner: Dictionary = {}     # Vector2i -> room id（已占用细胞）
var _margin: Dictionary = {}    # Vector2i -> true（净空细胞，房间不得进入）
var _corridor: Dictionary = {}  # Vector2i -> true（显式开凿的走廊/道路细胞）
var _halls: Array = []          # 节点膨出的小厅（交汇/楼梯口/大房入口）
var _interior: Dictionary = {}  # 室内细胞（房间+走廊+空腔）
var _atrium: Dictionary = {}    # 并成中庭的空腔细胞
var _room_cells: Dictionary = {}  # room id -> Array[Vector2i]

func generate_versioned(input_seed: int, _include_expansion: bool = false) -> Dictionary:
	rng.seed = input_seed
	_rooms = []
	_doors = []
	_obstacles = []
	_decor = []
	_hotspots = []
	_stairs = []
	_owner = {}
	_margin = {}
	_corridor = {}
	_room_cells = {}
	graph = {
		"schema": SCHEMA, "generator_version": GENERATOR_VERSION,
		"seed_text": str(input_seed), "floors": 2, "floor_height_m": FLOOR_HEIGHT_M,
		"organic": true, "cell_m": CELL,
		"f2_shift_cells": [F2_SHIFT.x, F2_SHIFT.y],
		"shell": {"rect": [0, 0, 1, 1], "width_m": 0.0, "depth_m": 0.0,
			"wall_thickness_m": WALL_THICKNESS_M, "mode": "organic_free_growth"},
		"navigation": {"cell_m": CELL, "agent_radius_m": AGENT_RADIUS_M,
			"diagonal_mode": "never", "floor_indexes": [1, 2]},
		"rooms": [], "doors": [], "corridors": [], "obstacles": [], "hotspots": [],
		"stairs": [], "spawn_anchors": [], "nodes": {}, "edges": [],
		"clusters": [], "open_areas": [], "decor": [],
	}
	_build_floor1()
	_build_floor2()
	_finish()
	return graph

# ───────────────────────── 细胞工具 ─────────────────────────

func _c2p(c: Vector2i) -> Vector2:
	return Vector2(float(c.x) * CELL, float(c.y) * CELL)

func _traffic(arch: String) -> float:
	return float(TRAFFIC.get(arch, 0.4))

## 人流 → 净空半宽（米）：公共房让出更宽的"道路"
func _margin_cells(arch: String) -> int:
	var t := _traffic(arch)
	return maxi(2, int(round(2.0 + 4.0 * t)))   # 1.0m ~ 3.0m

func _dist_ok(cell: Vector2i, margin: int) -> bool:
	# 与任何已占用细胞/他人净空的切比雪夫距离必须 ≥ margin（彼此的 margin 取大值）
	for dy in range(-margin, margin + 1):
		for dx in range(-margin, margin + 1):
			var q := cell + Vector2i(dx, dy)
			if _owner.has(q):
				return false
	return true

func _reserve_margin(cells: Array, margin: int) -> void:
	for c in cells:
		for dy in range(-margin, margin + 1):
			for dx in range(-margin, margin + 1):
				var q: Vector2i = (c as Vector2i) + Vector2i(dx, dy)
				if not _owner.has(q):
					_margin[q] = true

## 有机生长：从核心格出发随机加边界格，保持连通与紧凑
func _grow_room(arch: String, tier: String, anchor: Vector2i, target_cells: int) -> Array:
	var cells: Array = []
	var in_room: Dictionary = {}
	var margin := _margin_cells(arch)
	# 长宽上限必须容纳目标面积：target 格数开方 ×1.7（否则永远长不到目标、被判定失败）
	var max_extent := maxi(6, int(ceil(sqrt(float(target_cells)) * 1.7)))
	# 核心：1~2 格（小房 1 格，大房 4 格）
	var core_n := 4 if tier == "large" else (2 if tier == "medium" else 1)
	var cores: Array = []
	if core_n >= 4:
		cores = [anchor, anchor + Vector2i(1, 0), anchor + Vector2i(0, 1), anchor + Vector2i(1, 1)]
	elif core_n == 2:
		cores = [anchor, anchor + Vector2i(1, 0)]
	else:
		cores = [anchor]
	for c in cores:
		var cc: Vector2i = c
		if _owner.has(cc) or _margin.has(cc):
			return []
		if not _dist_ok(cc, margin):
			return []
	for c in cores:
		cells.append(c)
		in_room[c] = true
	var guard := 0
	while cells.size() < target_cells and guard < target_cells * 60:
		guard += 1
		# 候选：所有边界格（4 邻不在房内）
		var cands2: Array = []   # 与房内有 ≥2 邻（不会长出单格触须）
		var cands1: Array = []   # 只有 1 个邻（会形成凸齿——有机边界的主要来源）
		for c in cells:
			var cc2: Vector2i = c
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = cc2 + d
				if in_room.has(q) or _owner.has(q) or _margin.has(q):
					continue
				var n := 0
				for d2 in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if in_room.has(q + d2):
						n += 1
				# 长宽限制：包围盒不得超出 max_extent
				var lo := Vector2i(9999, 9999)
				var hi := Vector2i(-9999, -9999)
				for ec in cells:
					var ecc: Vector2i = ec
					lo = Vector2i(mini(lo.x, ecc.x), mini(lo.y, ecc.y))
					hi = Vector2i(maxi(hi.x, ecc.x), maxi(hi.y, ecc.y))
				var nlo := Vector2i(mini(lo.x, q.x), mini(lo.y, q.y))
				var nhi := Vector2i(maxi(hi.x, q.x), maxi(hi.y, q.y))
				if nhi.x - nlo.x + 1 > max_extent or nhi.y - nlo.y + 1 > max_extent:
					continue
				if not _dist_ok(q, margin):
					continue
				if n >= 2:
					cands2.append(q)
				else:
					cands1.append(q)
		var cands: Array = cands2
		# 25% 概率故意挑单邻格：长出凸齿/缺口的有机轮廓
		if not cands1.is_empty() and (cands2.is_empty() or rng.randf() < 0.25):
			cands = cands1
		if cands.is_empty():
			break
		var pick: Vector2i = cands[rng.randi_range(0, cands.size() - 1)]
		cells.append(pick)
		in_room[pick] = true
	return cells

func _place_organic(id: String, arch: String, tier: String, floor_i: int,
		privacy: String, cells: Array, major: bool, owner: String, unit: String) -> void:
	if cells.is_empty():
		return
	var lo := Vector2i(9999, 9999)
	var hi := Vector2i(-9999, -9999)
	for c in cells:
		var cc: Vector2i = c
		lo = Vector2i(mini(lo.x, cc.x), mini(lo.y, cc.y))
		hi = Vector2i(maxi(hi.x, cc.x), maxi(hi.y, cc.y))
		_owner[cc] = id
	_room_cells[id] = cells
	_reserve_margin(cells, _margin_cells(arch))
	var bbox := Rect2(_c2p(lo), Vector2(float(hi.x - lo.x + 1), float(hi.y - lo.y + 1)) * CELL)
	var cell_list: Array = []
	for c in cells:
		cell_list.append([(c as Vector2i).x, (c as Vector2i).y])
	var label := str(TEMPLATE_LABELS.get(arch, ""))
	if label == "":
		label = "居民私室" if privacy == "private" else ("共享前厅 / 门槛" if privacy == "threshold" else id)
	var record := {
		"id": id, "archetype": arch, "label": label, "floor": floor_i,
		"rect": rect_array(bbox), "position": position_array(bbox.get_center()),
		"size": [bbox.size.x, bbox.size.y],
		"area_m2": snappedf(float(cells.size()) * CELL * CELL, 0.01),
		"privacy": privacy, "major": major, "owner_id": owner, "unit_id": unit,
		"cells": cell_list, "cell_count": cells.size(),
		"traffic": _traffic(arch), "margin_m": float(_margin_cells(arch)) * CELL,
		"doors": [], "door_ids": [], "door_cells": [],
		"cluster_id": unit, "furniture_variant": rng.randi_range(0, 3),
		"clearance": {"turn_diameter_m": 1.5,
			"capacity": 8 if privacy == "threshold" else (6 if arch == "common_court" else 2)},
	}
	_rooms.append(record)
	graph.nodes[id] = {"id": id, "kind": "private_room" if privacy == "private"
		else ("threshold" if privacy == "threshold" else "room"),
		"floor": floor_i, "position": position_array(bbox.get_center()),
		"rect": rect_array(bbox), "room_id": id, "privacy": privacy,
		"cells": cell_list}

# ───────────────────────── 一层：有机生长 + 人流走廊 ─────────────────────────

func _build_floor1() -> void:
	# 中庭先长（人流最高 → 净空最宽，周围走廊最阔）
	var specs: Array = FLOOR1_SPECS.duplicate(true)
	var court: Dictionary = specs[0]
	var core_n := int(round(float(TIER_AREA["large"][0] + TIER_AREA["large"][1]) * 0.5 / (CELL * CELL)))
	var court_cells := _grow_room("common_court", "large", Vector2i(0, 0), core_n)
	if court_cells.is_empty():
		# 兜底：手工 4×4 核心
		court_cells = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]
	_place_organic("common_court", "common_court", "large", 1, "public",
		court_cells, true, "", "")
	# 其余按人流降序长：人流大的先占好位置，走廊自然绕着它们变宽
	var rest: Array = []
	for i in range(1, specs.size()):
		rest.append(specs[i])
	rest.sort_custom(func(a, b): return _traffic(str(a.id)) > _traffic(str(b.id)))
	for spec in rest:
		var arch := str(spec.id)
		var tier := str(spec.tier)
		var target := int(round(float(TIER_AREA[tier][0] + TIER_AREA[tier][1]) * 0.5 / (CELL * CELL)))
		var placed := false
		for attempt in range(120):
			var anchor := _find_anchor(arch)
			if anchor.x == 99999:
				continue
			var cells := _grow_room(arch, tier, anchor, target)
			if cells.size() >= int(float(target) * 0.55):
				_place_organic(arch, arch, tier, 1, str(spec.privacy), cells,
					tier != "small", "", "")
				placed = true
				break
		if not placed:
			push_warning("organic growth failed for " + arch)


## 从指定房（门槛厅）周围找锚点：保证卧室贴着厅长、走廊连通
func _find_anchor_near(arch: String, near_cells: Array) -> Vector2i:
	var margin := _margin_cells(arch)
	for attempt in range(24):
		if near_cells.is_empty():
			return Vector2i(99999, 99999)
		var hc: Vector2i = near_cells[rng.randi_range(0, near_cells.size() - 1)]
		var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
		var dir: Vector2i = dirs[rng.randi_range(0, 3)]
		for step in range(margin + 1, margin + 26):
			var q: Vector2i = hc + dir * step
			if _owner.has(q) or _margin.has(q):
				continue
			if _dist_ok(q, margin):
				return q
	return Vector2i(99999, 99999)

## 找一块"贴着走廊、又不侵占别人净空"的锚点：沿某房细胞向外走，
## 第一个既不在 _owner 也不在 _margin、且离所有房间 ≥ 自己净空的格。
func _find_anchor(arch: String) -> Vector2i:
	var margin := _margin_cells(arch)
	for attempt in range(30):
		if _rooms.is_empty():
			return Vector2i.ZERO
		var host: Dictionary = _rooms[rng.randi_range(0, _rooms.size() - 1)]
		var host_cells: Array = _room_cells[str(host.id)]
		if host_cells.is_empty():
			continue
		var hc: Vector2i = host_cells[rng.randi_range(0, host_cells.size() - 1)]
		var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
		var dir: Vector2i = dirs[rng.randi_range(0, 3)]
		for step in range(margin + 1, margin + 26):
			var q: Vector2i = hc + dir * step
			if _owner.has(q) or _margin.has(q):
				continue
			if _dist_ok(q, margin):
				return q
	return Vector2i(99999, 99999)

# ───────────────────────── 二层：私域单元 ─────────────────────────

func _build_floor2() -> void:
	# 二层与一层共用同一张细胞坐标系（整体 +F2_SHIFT 平移，保证 owner 唯一）；
	# 消费方用 manifest.f2_shift_cells 把二层坐标还原回本层局部坐标。
	var halls: Array = []
	for si in range(2):
		var hall_id := "unit_hall_%d" % (si + 1)
		var hcells: Array = []
		var guard := 0
		while hcells.is_empty() and guard < 40:
			guard += 1
			var anchor: Vector2i = F2_SHIFT + Vector2i(si * 14 + rng.randi_range(0, 3), rng.randi_range(0, 3))
			hcells = _grow_room(hall_id, "medium", anchor, 76)
		if hcells.is_empty():
			hcells = [F2_SHIFT + Vector2i(si * 14, 0), F2_SHIFT + Vector2i(si * 14 + 1, 0),
				F2_SHIFT + Vector2i(si * 14, 1), F2_SHIFT + Vector2i(si * 14 + 1, 1)]
		_place_organic(hall_id, hall_id, "medium", 2, "threshold", hcells, false, "", hall_id)
		halls.append(hall_id)
	# 8 间卧室：围绕两个门槛厅生长
	for bi in range(8):
		var unit := "unit_%02d" % ((bi / 2) + 1)
		var bed_id := "bedroom_%02d" % (bi + 1)
		var placed := false
		for attempt in range(220):
			var hall_id2: String = str(halls[bi % halls.size()])
			var hcells2: Array = _room_cells[hall_id2]
			var anchor2 := _find_anchor_near("bedroom", hcells2)
			if anchor2.x == 99999:
				continue
			var cells2 := _grow_room("bedroom", "small", anchor2, 56)
			if cells2.size() >= 28:
				_place_organic(bed_id, "bedroom", "small", 2, "private", cells2,
					false, "resident_%02d" % (bi + 1), unit)
				placed = true
				break
		if not placed:
			push_warning("bedroom growth failed: " + bed_id)

# ───────────────────────── 门 / 口袋 / 家具 / 收尾 ─────────────────────────

## 走廊：显式开凿（这正是"道路按人流定宽"的落点）。
## 每层从人流最高的房间起，按人流降序把其余房间接到"已连通路网"上，
## 通道宽度 = f(该房人流)：中庭 2.0m、餐厨 1.8m、私室 1.0m。
func _build_corridors() -> void:
	_corridor = {}
	for floor_i in [1, 2]:
		var rooms_f: Array = []
		for r in _rooms:
			if int((r as Dictionary).get("floor", 0)) == floor_i:
				rooms_f.append(r)
		if rooms_f.is_empty():
			continue
		rooms_f.sort_custom(func(a, b):
			return float((a as Dictionary).get("traffic", 0.0)) > float((b as Dictionary).get("traffic", 0.0)))
		# 种子：人流最高的房间，沿其外缘铺一圈"主廊"
		var seed_room: Dictionary = rooms_f[0]
		_ring_corridor(_room_cells[str(seed_room.id)] as Array, _width_cells(str(seed_room.archetype)))
		# 其余房间：从**已连通路网**出发，只穿房间外的自由格，接到目标房外缘
		for i in range(1, rooms_f.size()):
			var room: Dictionary = rooms_f[i]
			var rid := str(room.id)
			var cells: Array = _room_cells.get(rid, [])
			if cells.is_empty():
				continue
			var w := _width_cells(str(room.archetype))
			if not _connect_room(cells, w):
				push_warning("corridor connect failed: " + rid)
				_ring_corridor(cells, w)

## 通道宽度（细胞数）：人流 1.0 → 4 格 = 2.0m；0.22 → 2 格 = 1.0m
func _width_cells(arch: String) -> int:
	return clampi(int(round(2.0 + 2.0 * _traffic(arch))), 2, 4)

## 沿房间外缘铺一圈走廊（保证起点房间周围有路）
func _ring_corridor(cells: Array, width: int) -> void:
	var r := int((width - 1) / 2) + 1
	for c in cells:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var q: Vector2i = (c as Vector2i) + Vector2i(dx, dy)
				if not _owner.has(q):
					_corridor[q] = true

## 把一间房接到已连通路网：多源 BFS（源=现有走廊格），只走房间外的自由格，
## 终点=与目标房相邻的自由格。这样走廊永远是一个整体，且不穿房而过。
func _connect_room(to_cells: Array, width: int) -> bool:
	if _corridor.is_empty():
		_ring_corridor(to_cells, width)
		return true
	var goals: Dictionary = {}
	for c in to_cells:
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = (c as Vector2i) + d
			if not _owner.has(q):
				goals[q] = true
	if goals.is_empty():
		return false
	var prev: Dictionary = {}
	var seen: Dictionary = {}
	var queue: Array = []
	for c in _corridor.keys():
		seen[c] = true
		queue.append(c)
	var head := 0
	var hit := Vector2i(99999, 99999)
	var guard := 0
	while head < queue.size() and guard < 400000:
		guard += 1
		var cur: Vector2i = queue[head]
		head += 1
		if goals.has(cur):
			hit = cur
			break
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = cur + d
			if seen.has(q) or _owner.has(q):
				continue
			seen[q] = true
			prev[q] = cur
			queue.append(q)
	if hit.x == 99999:
		return false
	var path: Array = [hit]
	var walk: Vector2i = hit
	while prev.has(walk):
		walk = prev[walk]
		path.append(walk)
	var r := maxi(1, int((width - 1) / 2))
	for pcell in path:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var q: Vector2i = (pcell as Vector2i) + Vector2i(dx, dy)
				if not _owner.has(q):
					_corridor[q] = true
	return true

func _is_room_cell(c: Vector2i) -> bool:
	return _owner.has(c)

func _free_neighbors(c: Vector2i) -> Array:
	var out: Array = []
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var q: Vector2i = c + d
		if not _owner.has(q):
			out.append(q)
	return out

## 门：房间细胞 ↔ 走廊细胞。选走廊更开阔的方向；门宽随人流失
func _build_doors() -> void:
	for r in _rooms:
		var room: Dictionary = r
		var cells: Array = _room_cells[str(room.id)]
		var cands: Array = []
		for c in cells:
			var cc: Vector2i = c
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var f: Vector2i = cc + d
				if _owner.has(f) or not _corridor.has(f):
					continue
				var open := 0
				for d2 in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if _corridor.has(f + d2):
						open += 1
				cands.append({"in": cc, "out": f, "open": open, "dir": d})
		if cands.is_empty():
			continue
		cands.sort_custom(func(a, b): return int(a.open) > int(b.open))
		var width_cells := _width_cells(str(room.archetype))
		var used_dirs: Dictionary = {}
		var made := 0
		for cnd in cands:
			if made >= 2:
				break
			var cd: Dictionary = cnd
			var dvec: Vector2i = cd["dir"]
			if used_dirs.has(dvec):
				continue
			used_dirs[dvec] = true
			var did := "door_%s_%d" % [str(room.id), made]
			var door := {"id": did, "room_id": str(room.id), "a": "", "floor": int(room.floor),
				"kind": "organic_door", "width_cells": width_cells,
				"width_m": float(width_cells) * CELL,
				"cells": [[(cd["in"] as Vector2i).x, (cd["in"] as Vector2i).y],
					[(cd["out"] as Vector2i).x, (cd["out"] as Vector2i).y]],
				"traffic": _traffic(str(room.archetype)),
				"rect": rect_array(Rect2(_c2p(cd["out"]) - Vector2.ONE * CELL * 0.5,
					Vector2.ONE * CELL * float(width_cells))),
				"access_keys": [str(room.id)] if str(room.privacy) == "permission" else [],
				"public": str(room.privacy) == "public"}
			_doors.append(door)
			room.doors.append(door.duplicate(true))
			room.door_ids.append(did)
			var dcells: Array = room.door_cells
			dcells.append([(cd["in"] as Vector2i).x, (cd["in"] as Vector2i).y])
			room.door_cells = dcells
			graph.edges.append({"id": did, "a": str(room.id), "b": "corridor",
				"kind": "door", "public": bool(door.public),
				"access_keys": door.access_keys, "floor": int(room.floor)})
			made += 1

## 口袋回吸：被单一房间完全包围的自由格并回该房间；其余残留标记为 void
func _absorb_pockets() -> void:
	# 门口格与门外格绝不能并回房间（否则门就通到墙里）
	var door_guard: Dictionary = {}
	for d in _doors:
		for c in ((d as Dictionary).get("cells", []) as Array):
			door_guard[Vector2i(int(c[0]), int(c[1]))] = true
	var free_cells: Dictionary = {}
	for c in _owner.keys():
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = (c as Vector2i) + d
			if not _owner.has(q):
				free_cells[q] = true
	var seen: Dictionary = {}
	var pockets: Array = []
	for f in free_cells.keys():
		if seen.has(f):
			continue
		# flood
		var comp: Array = []
		var stack: Array = [f]
		seen[f] = true
		var border_owners: Dictionary = {}
		var guard := 0
		while not stack.is_empty() and guard < 4000:
			guard += 1
			var cur: Vector2i = stack.pop_back()
			comp.append(cur)
			for d2 in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q2: Vector2i = cur + d2
				if _owner.has(q2):
					border_owners[_owner[q2]] = true
				elif free_cells.has(q2) and not seen.has(q2):
					seen[q2] = true
					stack.append(q2)
		if comp.size() <= 22 and border_owners.size() == 1:
			var guarded := false
			for gc in comp:
				if door_guard.has(gc):
					guarded = true
					break
			if guarded:
				continue
			# 完全被一间房包围 → 并进它（房间形状更有机，走廊不留死口袋）
			var rid := str(border_owners.keys()[0])
			for cc3 in comp:
				_owner[cc3] = rid
				(_room_cells[rid] as Array).append(cc3)
	# 重新计算房间的 bbox / area / cells（回吸后变大）
	for r in _rooms:
		var room: Dictionary = r
		var rid2 := str(room.id)
		var cells3: Array = _room_cells.get(rid2, [])
		if cells3.is_empty():
			continue
		var lo := Vector2i(9999, 9999)
		var hi := Vector2i(-9999, -9999)
		for c in cells3:
			var cc4: Vector2i = c
			lo = Vector2i(mini(lo.x, cc4.x), mini(lo.y, cc4.y))
			hi = Vector2i(maxi(hi.x, cc4.x), maxi(hi.y, cc4.y))
		var bbox2 := Rect2(_c2p(lo),
			Vector2(float(hi.x - lo.x + 1), float(hi.y - lo.y + 1)) * CELL)
		room["rect"] = rect_array(bbox2)
		room["position"] = position_array(bbox2.get_center())
		room["size"] = [bbox2.size.x, bbox2.size.y]
		room["area_m2"] = snappedf(float(cells3.size()) * CELL * CELL, 0.01)
		room["cell_count"] = cells3.size()
		var cl: Array = []
		for c in cells3:
			cl.append([(c as Vector2i).x, (c as Vector2i).y])
		room["cells"] = cl

## 家具：只放在房间细胞上，避开门口与门→房心的 L 动线
func _build_furniture() -> void:
	for r in _rooms:
		var room: Dictionary = r
		var rid := str(room.id)
		var arch := str(room.archetype)
		var cells: Array = _room_cells.get(rid, [])
		if cells.is_empty():
			continue
		var bbox := as_rect(room.get("rect", []))
		var center := bbox.get_center()
		var set: Array = FURNITURE.get(arch, [])
		var variant := int(room.get("furniture_variant", 0))
		for fi in range(set.size()):
			var piece: Array = set[fi]
			var kind := str(piece[0])
			var pw: float = float(piece[3])
			var pd: float = float(piece[4])
			var rel := Vector2(float(piece[1]), float(piece[2]))
			if variant & 1 == 1:
				rel.x = 1.0 - rel.x
			if variant & 2 == 2:
				rel.y = 1.0 - rel.y
			var spot := _fit_spot(cells, bbox, center, rel, Vector2(pw, pd), room)
			if spot.size.x <= 0.0:
				continue
			if kind == "mat":
				_decor.append({"floor": int(room.floor), "room_id": rid,
					"rect": rect_array(spot), "kind": "mat"})
				continue
			_obstacles.append({"id": "ob_%s_%d" % [rid, fi], "floor": int(room.floor),
				"room_id": rid, "rect": rect_array(spot), "kind": kind,
				"h_m": float(KIND_H.get(kind, 0.8))})
		if RUGS.has(arch):
			var rg: Array = RUGS[arch]
			var rw: float = minf(float(rg[2]), bbox.size.x - 1.0)
			var rd: float = minf(float(rg[3]), bbox.size.y - 1.0)
			if rw > 0.8 and rd > 0.8:
				var rc := bbox.position + Vector2(float(rg[0]) * bbox.size.x, float(rg[1]) * bbox.size.y)
				_decor.append({"floor": int(room.floor), "room_id": rid,
					"rect": rect_array(Rect2(rc - Vector2(rw, rd) * 0.5, Vector2(rw, rd))),
					"kind": "rug"})

## 在房间细胞集合内找一个能放下 size 的位置：所有覆盖格都必须是本房细胞，
## 且不压门格、不压门→房心的 L 动线。
func _fit_spot(cells: Array, bbox: Rect2, center: Vector2, rel: Vector2,
		size: Vector2, room: Dictionary) -> Rect2:
	var in_room: Dictionary = {}
	for c in cells:
		in_room[c] = true
	var want := bbox.position + Vector2(rel.x * bbox.size.x, rel.y * bbox.size.y)
	var cands: Array = [want]
	for fy in [0.16, 0.5, 0.84]:
		for fx in [0.16, 0.5, 0.84]:
			cands.append(bbox.position + Vector2(fx * bbox.size.x, fy * bbox.size.y))
	cands.sort_custom(func(a, b): return (a as Vector2).distance_to(want) < (b as Vector2).distance_to(want))
	var door_cells: Dictionary = {}
	for dc in (room.get("door_cells", []) as Array):
		door_cells[Vector2i(int(dc[0]), int(dc[1]))] = true
	for cand in cands:
		var spot := Rect2((cand as Vector2) - size * 0.5, size)
		if not bbox.grow(0.1).encloses(spot):
			continue
		# 覆盖格必须全是本房细胞
		var ok := true
		var cx0 := int(floor((spot.position.x - bbox.position.x) / CELL))
		var cy0 := int(floor((spot.position.y - bbox.position.y) / CELL))
		var nx := int(ceil(size.x / CELL))
		var ny := int(ceil(size.y / CELL))
		var base := Vector2i(int(round(bbox.position.x / CELL)), int(round(bbox.position.y / CELL)))
		for gy in range(ny):
			for gx in range(nx):
				var q: Vector2i = base + Vector2i(cx0 + gx, cy0 + gy)
				if not in_room.has(q):
					ok = false
					break
			if not ok:
				break
		if not ok:
			continue
		# 不压门口、不压房心
		if spot.grow(0.35).has_point(center):
			continue
		var hits := false
		for dc2 in door_cells.keys():
			var dp := _c2p(dc2) + Vector2.ONE * CELL * 0.5
			if spot.grow(0.4).has_point(dp):
				hits = true
				break
		if hits:
			continue
		# 不压门→房心的动线
		var blocked := false
		for dc3 in door_cells.keys():
			var dp3 := _c2p(dc3) + Vector2.ONE * CELL * 0.5
			var vert := Rect2(dp3.x - 0.55, minf(dp3.y, center.y), 1.1, absf(center.y - dp3.y))
			var horz := Rect2(minf(dp3.x, center.x), center.y - 0.55, absf(center.x - dp3.x), 1.1)
			if positive_overlap(spot.grow(0.3), vert) or positive_overlap(spot.grow(0.3), horz):
				blocked = true
				break
		if blocked:
			continue
		return spot
	return Rect2()

func _build_stairs() -> void:
	# 楼梯：一层中庭/餐厨各一格 → 二层门槛厅一格
	var pairs := [["common_court", "unit_hall_1"], ["dining_kitchen", "unit_hall_2"]]
	for i in range(pairs.size()):
		var a_id: String = pairs[i][0]
		var b_id: String = pairs[i][1]
		var ac: Array = _room_cells.get(a_id, [])
		var bc: Array = _room_cells.get(b_id, [])
		if ac.is_empty() or bc.is_empty():
			continue
		var pa: Vector2i = ac[int(ac.size() / 2)]
		var pb: Vector2i = bc[int(bc.size() / 2)]
		_stairs.append({"id": "stair_%d" % (i + 1),
			"footprint": rect_array(Rect2(_c2p(pa), Vector2.ONE * CELL * 2.0)),
			"portals": [
				{"floor": 1, "room_id": a_id,
					"rect": rect_array(Rect2(_c2p(pa), Vector2.ONE * CELL)),
					"cells": [[pa.x, pa.y]]},
				{"floor": 2, "room_id": b_id,
					"rect": rect_array(Rect2(_c2p(pb), Vector2.ONE * CELL)),
					"cells": [[pb.x, pb.y]]},
			]})

## 节点膨成小厅：走廊交汇处、楼梯口、中庭/门槛厅入口，向外扩张成"过厅"。
## 用户 2026-11-12 选：走廊保持宽窄梯度，但在节点处局部放出一个小厅。
func _bulge_halls() -> void:
	_halls = []
	var nodes: Array = []
	# 1) 走廊交汇：4 邻里 ≥3 格是走廊（T 型/十字）
	for c in _corridor.keys():
		var cc: Vector2i = c
		var n := 0
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if _corridor.has(cc + d):
				n += 1
		if n >= 3:
			nodes.append({"cell": cc, "kind": "junction", "r": 2})
	# 2) 楼梯口：门口外放成小厅（上下楼要缓冲）
	for st in _stairs:
		for portal in (st as Dictionary).get("portals", []):
			var pcells: Array = (portal as Dictionary).get("cells", [])
			if pcells.is_empty():
				continue
			var pc := Vector2i(int(pcells[0][0]), int(pcells[0][1]))
			# 找楼梯口外侧最近的走廊格
			var best := Vector2i(99999, 99999)
			var best_d := 1e9
			for c2 in _corridor.keys():
				var d2 := Vector2(c2 as Vector2i).distance_to(Vector2(pc))
				if d2 < best_d:
					best_d = d2
					best = c2
			if best.x != 99999 and best_d <= 6.0:
				nodes.append({"cell": best, "kind": "stair", "r": 2})
	# 3) 房间入口：大公共房（traffic ≥ 0.55）门外放一格小厅
	for d3 in _doors:
		var dd: Dictionary = d3
		if float(dd.get("traffic", 0.0)) < 0.55:
			continue
		var cp: Array = dd.get("cells", [])
		if cp.size() < 2:
			continue
		nodes.append({"cell": Vector2i(int(cp[1][0]), int(cp[1][1])),
			"kind": "entry", "r": 1})
	# 执行膨胀：只占自由格，绝不侵入房间。
	# 相邻节点合并（否则每个交汇格都变成一个小厅，整条走廊都会膨掉）。
	var placed: Array = []
	for node in nodes:
		var nd: Dictionary = node
		var c3: Vector2i = nd["cell"]
		var r: int = int(nd["r"])
		var too_close := false
		for pc in placed:
			var pd: Dictionary = pc
			if (pd["cell"] as Vector2i).distance_to(Vector2(c3)) < float(int(pd["r"]) + r + 2):
				too_close = true
				break
		if too_close:
			continue
		var added := 0
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				# 圆形而非方形，厅才有"膨出"的观感
				if dx * dx + dy * dy > r * r:
					continue
				var q: Vector2i = c3 + Vector2i(dx, dy)
				if _owner.has(q):
					continue
				if not _corridor.has(q):
					_corridor[q] = true
					added += 1
		if added > 0:
			placed.append({"cell": c3, "r": r})
			_halls.append({"id": "hall_%d" % (_halls.size() + 1),
				"center": [c3.x, c3.y], "radius_m": float(r) * CELL,
				"kind": str(nd["kind"]), "cells_added": added})

func _finish() -> void:
	_smooth_rooms()
	_refresh_room_records()
	_build_corridors()
	_build_doors()
	_build_stairs()
	_bulge_halls()
	_build_envelope()
	_build_furniture()
	_build_partitions()
	# 走廊统计：人流决定宽度，这是"道路节奏"的可复核数字
	var free_cells: Dictionary = {}
	for c in _owner.keys():
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = (c as Vector2i) + d
			if not _owner.has(q):
				free_cells[q] = true
	# 每个走廊格到最近门的距离 → 该处走廊宽度感
	var lo := Vector2i(9999, 9999)
	var hi := Vector2i(-9999, -9999)
	# shell 只按一层算（二层有偏移，单独成板）
	for r0 in _rooms:
		var room0: Dictionary = r0
		if int(room0.floor) != 1:
			continue
		for c in (_room_cells[str(room0.id)] as Array):
			var cc0: Vector2i = c
			lo = Vector2i(mini(lo.x, cc0.x), mini(lo.y, cc0.y))
			hi = Vector2i(maxi(hi.x, cc0.x), maxi(hi.y, cc0.y))
	var shell_rect := Rect2(_c2p(lo - Vector2i(2, 2)),
		Vector2(float(hi.x - lo.x + 5), float(hi.y - lo.y + 5)) * CELL)
	graph.shell = {"rect": rect_array(shell_rect), "width_m": shell_rect.size.x,
		"depth_m": shell_rect.size.y, "wall_thickness_m": WALL_THICKNESS_M,
		"mode": "organic_free_growth"}
	# 热点：房心
	for r in _rooms:
		var room: Dictionary = r
		_hotspots.append({"id": "hotspot_%s" % str(room.id), "floor": int(room.floor),
			"room_id": str(room.id), "position": room.get("position", [0.0, 0.0]),
			"kind": str(room.archetype), "public": str(room.privacy) == "public"})
	# 出生点：卧室优先
	var spawn: Array = []
	for r in _rooms:
		if str((r as Dictionary).get("privacy", "")) == "private":
			spawn.append(r)
	for i in range(RESIDENT_COUNT):
		var tr: Dictionary = (spawn[i % maxi(spawn.size(), 1)] as Dictionary) \
			if not spawn.is_empty() else _room_by_id("common_court")
		if tr.is_empty():
			continue
		graph.spawn_anchors.append({"resident_id": "resident_%02d" % (i + 1),
			"room_id": str(tr.get("id", "")), "floor": int(tr.get("floor", 2)),
			"position": tr.get("position", [0.0, 0.0])})
	graph.rooms = _rooms
	graph.doors = _doors
	graph.obstacles = _obstacles
	graph.decor = _decor
	graph.hotspots = _hotspots
	graph.stairs = _stairs
	graph.major_room_count = _rooms.size()
	graph.diagnostics = []
	# 走廊细胞（显式开凿，供渲染与寻路直接使用）
	var free_list: Array = []
	for f in _corridor.keys():
		free_list.append([(f as Vector2i).x, (f as Vector2i).y])
	graph["free_cells"] = free_list
	graph["halls"] = _halls
	_build_content_layer()

func _build_content_layer() -> void:
	var content := {
		"version": "shift-content-v0.1",
		"seed": int(str(graph.get("seed_text", "0"))),
		"generator_version": GENERATOR_VERSION,
		"facilities": [], "containers": [], "search_points": [],
		"event_anchors": [], "ecology_assets": []
	}
	var facility_by_arch := {
		"dining_kitchen": [{"kind":"station", "id":"ration", "label":"配给/厨房"}],
		"maintenance": [{"kind":"station", "id":"water", "label":"净水台"}, {"kind":"station", "id":"maintenance", "label":"维护台"}],
		"storage": [{"kind":"station", "id":"storage_audit", "label":"储藏盘点"}],
		"archive": [{"kind":"station", "id":"archive", "label":"档案核查"}],
		"common_court": [{"kind":"station", "id":"social", "label":"公共议事"}],
		"maker": [{"kind":"station", "id":"liaison", "label":"通讯台"}],
		"interview_a": [{"kind":"station", "id":"interview", "label":"访谈 A"}],
		"interview_b": [{"kind":"station", "id":"interview", "label":"访谈 B"}]
	}
	var search_arch := {"storage": ["parts", "filter", "tool"], "maintenance": ["parts", "filter", "tool"],
		"dining_kitchen": ["raw_food", "processed_food"], "archive": ["note_slip", "evidence"],
		"bedroom": ["personal_effect", "evidence"], "common_court": ["lost_property", "food"]}
	var event_arch := {"common_court": "social", "lounge": "encounter", "archive": "record", "interview_a": "testimony", "interview_b": "testimony", "maintenance": "fault"}
	var ecology_arch := {"maker": "crop_plot", "common_court": "animal_pen"}
	for room_index in range(_rooms.size()):
		var room: Dictionary = _rooms[room_index]
		var rid := str(room.get("id", ""))
		var arch := str(room.get("archetype", ""))
		var floor := int(room.get("floor", 1))
		var base: Array = room.get("position", [0.0, 0.0])
		var variant := int(room.get("furniture_variant", 0))
		var local_seed := int(str(graph.get("seed_text", "0"))) + room_index * 7919 + variant * 97
		var offset := Vector2(float(posmod(local_seed, 5) - 2) * 0.18, float(posmod(local_seed / 5, 5) - 2) * 0.18)
		var pos := [float(base[0]) + offset.x, float(base[1]) + offset.y]
		for fac in facility_by_arch.get(arch, []):
			var fd: Dictionary = fac
			content.facilities.append({"id":"facility_%s_%s" % [rid, str(fd.id)], "kind":str(fd.kind), "facility_id":str(fd.id), "label":str(fd.label), "room_id":rid, "floor":floor, "position":pos, "variant":variant, "access":str(room.get("privacy", "public")), "source_seed":int(str(graph.get("seed_text", "0")))})
		if search_arch.has(arch):
			var container := {"id":"container_%s" % rid, "room_id":rid, "floor":floor, "position":pos, "variant":variant, "capacity":1 + posmod(local_seed, 3), "content_tags":search_arch[arch], "search_hours":1 + posmod(local_seed, 2), "discovered":false, "source_seed":int(str(graph.get("seed_text", "0")))}
			# 后勤区按门禁执行，私室/证词/档案不走资源搜查。
			if arch in ["storage", "maintenance", "dining_kitchen"] and str(room.get("privacy", "")) in ["public", "permission"]:
				var tags: Array = search_arch[arch]
				var draw := int(hash("%s:%s:resupply" % [local_seed, rid]))
				container["supply"] = {"kind":str(tags[posmod(draw, tags.size())]), "amount":1 + posmod(draw >> 8, int(container.capacity))}
			content.containers.append(container)
			content.search_points.append({"id":"search_%s" % rid, "container_id":str(container.id), "room_id":rid, "floor":floor, "position":pos, "requires_arrival":true, "requires_search":true, "risk":0.05 + float(posmod(local_seed, 4)) * 0.05})
		if event_arch.has(arch):
			content.event_anchors.append({"id":"event_%s" % rid, "room_id":rid, "floor":floor, "position":pos, "event_kind":str(event_arch[arch]), "source_seed":int(str(graph.get("seed_text", "0")))})
		if ecology_arch.has(arch):
			content.ecology_assets.append({"id":"%s_%s" % [str(ecology_arch[arch]), rid], "room_id":rid, "floor":floor, "position":pos, "asset_kind":str(ecology_arch[arch]), "phase":"planned", "source_seed":int(str(graph.get("seed_text", "0")))})
	graph["content_layer"] = content

## 内部二级隔断（用户 2026-11-12 选）：大房间用 L 形半隔断分出睡眠/贮藏/备餐区。
## 隔断高 1.15m，不封路（validate 会检查不堵门、不堵动线）。
const PARTITION_ROOMS := ["common_court", "dining_kitchen", "maker", "maintenance",
	"lounge", "reading", "storage"]

func _build_partitions() -> void:
	for r in _rooms:
		var room: Dictionary = r
		var arch := str(room.archetype)
		if not PARTITION_ROOMS.has(arch):
			continue
		var cells: Array = _room_cells.get(str(room.id), [])
		if cells.size() < 40:
			continue
		var bbox := as_rect(room.get("rect", []))
		# 在房心偏一侧画一撇 L 形：先横后竖，长度取房间尺寸的 45%/35%
		var h_len: float = bbox.size.x * 0.45
		var v_len: float = bbox.size.y * 0.35
		var thick := 0.16
		var cx := bbox.position.x + bbox.size.x * 0.62
		var cy := bbox.position.y + bbox.size.y * 0.42
		var runs: Array = [
			Rect2(Vector2(cx - h_len * 0.5, cy), Vector2(h_len, thick)),
			Rect2(Vector2(cx, cy - v_len * 0.5), Vector2(thick, v_len)),
		]
		for run in runs:
			var rect: Rect2 = run
			if _overlaps_door_or_stair(rect, room):
				continue
			# 必须完全落在本房细胞上，且不压房心/门动线
			if not _rect_on_room_cells(rect, cells):
				continue
			if rect.grow(0.7).has_point(bbox.get_center()):
				continue
			_obstacles.append({"id": "part_%s_%d" % [str(room.id), _obstacles.size()],
				"floor": int(room.floor), "room_id": str(room.id),
				"rect": rect_array(rect), "kind": "partition", "h_m": 1.15})

func _overlaps_door_or_stair(rect: Rect2, room: Dictionary) -> bool:
	for d in _doors:
		var dd: Dictionary = d
		if int(dd.get("floor", 0)) != int(room.floor):
			continue
		if positive_overlap(rect.grow(0.35), as_rect(dd.get("rect", []))):
			return true
	for st in _stairs:
		for portal in (st as Dictionary).get("portals", []):
			var pd: Dictionary = portal
			if int(pd.get("floor", 0)) != int(room.floor):
				continue
			if positive_overlap(rect.grow(0.35), as_rect(pd.get("rect", []))):
				return true
	return false

func _rect_on_room_cells(rect: Rect2, cells: Array) -> bool:
	var setd: Dictionary = {}
	for c in cells:
		setd[c] = true
	var base := Vector2i(int(round(rect.position.x / CELL)), int(round(rect.position.y / CELL)))
	var nx := maxi(1, int(ceil(rect.size.x / CELL)))
	var ny := maxi(1, int(ceil(rect.size.y / CELL)))
	for gy in range(ny):
		for gx in range(nx):
			if not setd.has(base + Vector2i(gx, gy)):
				return false
	return true

## 形态学平滑：去掉"单格毛刺"（≤1 邻的细胞）与"单格凹口"（≥3 邻的空缺），
## 让细胞团的轮廓从"像素锯齿"变成建筑级的折线边。
func _smooth_rooms() -> void:
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for pass_i in range(2):
		for r in _rooms:
			var room: Dictionary = r
			var rid := str(room.id)
			var cells: Array = _room_cells.get(rid, [])
			if cells.size() < 12:
				continue
			var setd: Dictionary = {}
			for c in cells:
				setd[c] = true
			# 1) 摘掉毛刺（不能摘到门格：门必须在房间细胞上）
			var door_guard2: Dictionary = {}
			for dd0 in _doors:
				for c0 in ((dd0 as Dictionary).get("cells", []) as Array):
					door_guard2[Vector2i(int(c0[0]), int(c0[1]))] = true
			var spikes: Array = []
			for c in cells:
				if door_guard2.has(c):
					continue
				var n := 0
				for d in dirs:
					if setd.has((c as Vector2i) + d):
						n += 1
				if n <= 1:
					spikes.append(c)
			if cells.size() - spikes.size() >= 9:
				for c in spikes:
					cells.erase(c)
					setd.erase(c)
					_owner.erase(c)
			# 2) 补凹口（3 邻是房间的空格并进来）
			var fills: Array = []
			var lo := Vector2i(9999, 9999)
			var hi := Vector2i(-9999, -9999)
			for c in cells:
				var cc: Vector2i = c
				lo = Vector2i(mini(lo.x, cc.x), mini(lo.y, cc.y))
				hi = Vector2i(maxi(hi.x, cc.x), maxi(hi.y, cc.y))
			for gy in range(lo.y - 1, hi.y + 2):
				for gx in range(lo.x - 1, hi.x + 2):
					var q := Vector2i(gx, gy)
					if setd.has(q) or _owner.has(q) or _corridor.has(q):
						continue
					var n2 := 0
					for d in dirs:
						if setd.has(q + d):
							n2 += 1
					if n2 >= 3:
						fills.append(q)
			for q in fills:
				cells.append(q)
				setd[q] = true
				_owner[q] = rid
			_room_cells[rid] = cells

## 围护：把"房间 + 走廊"围成一个**室内整体**——
## 从外向内 flood，没被淹到的就是室内；室内与室外之间的边即**外墙**。
## 室内空洞若贴着走廊，就并成"中庭"（可走），其余保留为结构填充。
## 平滑会改变细胞集合：必须把 rect/position/area/cells 全部重算回写，
## 否则验证器读的是旧表、门读的是新表（实测 door_out_not_corridor）。
func _refresh_room_records() -> void:
	for r in _rooms:
		var room: Dictionary = r
		var rid := str(room.id)
		var cells: Array = _room_cells.get(rid, [])
		if cells.is_empty():
			continue
		var lo := Vector2i(9999, 9999)
		var hi := Vector2i(-9999, -9999)
		for c in cells:
			var cc: Vector2i = c
			lo = Vector2i(mini(lo.x, cc.x), mini(lo.y, cc.y))
			hi = Vector2i(maxi(hi.x, cc.x), maxi(hi.y, cc.y))
		var bbox := Rect2(_c2p(lo),
			Vector2(float(hi.x - lo.x + 1), float(hi.y - lo.y + 1)) * CELL)
		var cell_list: Array = []
		for c in cells:
			cell_list.append([(c as Vector2i).x, (c as Vector2i).y])
		room["rect"] = rect_array(bbox)
		room["position"] = position_array(bbox.get_center())
		room["size"] = [bbox.size.x, bbox.size.y]
		room["area_m2"] = snappedf(float(cells.size()) * CELL * CELL, 0.01)
		room["cells"] = cell_list
		room["cell_count"] = cells.size()
		graph.nodes[rid]["rect"] = rect_array(bbox)
		graph.nodes[rid]["position"] = position_array(bbox.get_center())
		graph.nodes[rid]["cells"] = cell_list

func _build_envelope() -> void:
	_interior = {}
	_atrium = {}
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var f2_y := int(graph.get("f2_shift_cells", [0, 200])[1])
	for floor_i in [1, 2]:
		var occ: Dictionary = {}
		var lo := Vector2i(9999, 9999)
		var hi := Vector2i(-9999, -9999)
		var in_floor := func(c: Vector2i) -> bool:
			return (c.y < f2_y / 2) if floor_i == 1 else (c.y >= f2_y / 2)
		for c in _owner.keys():
			var cc: Vector2i = c
			if not in_floor.call(cc):
				continue
			occ[cc] = true
			lo = Vector2i(mini(lo.x, cc.x), mini(lo.y, cc.y))
			hi = Vector2i(maxi(hi.x, cc.x), maxi(hi.y, cc.y))
		for c in _corridor.keys():
			var cc2: Vector2i = c
			if not in_floor.call(cc2):
				continue
			occ[cc2] = true
			lo = Vector2i(mini(lo.x, cc2.x), mini(lo.y, cc2.y))
			hi = Vector2i(maxi(hi.x, cc2.x), maxi(hi.y, cc2.y))
		if occ.is_empty():
			continue
		lo -= Vector2i(3, 3)
		hi += Vector2i(3, 3)
		# 从包围盒外侧 flood：能淹到的 = 室外
		var ext: Dictionary = {}
		var stack: Array = []
		for gx in range(lo.x, hi.x + 1):
			for gy in [lo.y, hi.y]:
				var q := Vector2i(gx, gy)
				if not occ.has(q) and not ext.has(q):
					ext[q] = true
					stack.append(q)
		for gy in range(lo.y, hi.y + 1):
			for gx in [lo.x, hi.x]:
				var q2 := Vector2i(gx, gy)
				if not occ.has(q2) and not ext.has(q2):
					ext[q2] = true
					stack.append(q2)
		var guard := 0
		while not stack.is_empty() and guard < 400000:
			guard += 1
			var cur: Vector2i = stack.pop_back()
			for d in dirs:
				var q3: Vector2i = cur + d
				if q3.x < lo.x or q3.y < lo.y or q3.x > hi.x or q3.y > hi.y:
					continue
				if occ.has(q3) or ext.has(q3):
					continue
				ext[q3] = true
				stack.append(q3)
		# 室内 = 占用（房间+走廊） ∪ 被围住的空腔
		for q4 in occ.keys():
			_interior[q4] = true
		for gy in range(lo.y, hi.y + 1):
			for gx in range(lo.x, hi.x + 1):
				var q5 := Vector2i(gx, gy)
				if occ.has(q5) or ext.has(q5):
					continue
				_interior[q5] = true
				_atrium[q5] = true
	# 中庭并进走廊（可走、可铺地），否则室内有空地却走不过去
	for q6 in _atrium.keys():
		_corridor[q6] = true
	graph["interior_cells"] = _dict_cells(_interior)
	graph["atrium_cells"] = _dict_cells(_atrium)

func _dict_cells(d: Dictionary) -> Array:
	var out: Array = []
	for c in d.keys():
		out.append([(c as Vector2i).x, (c as Vector2i).y])
	return out

func _room_by_id(id: String) -> Dictionary:
	for r in _rooms:
		if str((r as Dictionary).get("id", "")) == id:
			return r
	return {}