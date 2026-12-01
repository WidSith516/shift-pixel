extends "res://building_room_graph.gd"
## room-graph-v4.0 — 无轮廓自由生长（用户反馈：不需要方形区域布局，保证连通即可）。
##
## 算法：从核心房间（公共中庭）出发，每个新房间沿已建房间的某条边"贴附生长"
## （共享一段 ≥1.2m 的边并开门），形态完全由种子决定——L 形、梳形、指形都可能。
## 一层 = 公共/需许可房；二层 = 4 组私域单元（门槛厅 + 卧室×2），楼梯井先落位，
## 二层围绕楼梯厅生长，保证竖向连通。树状骨架 + 概率加环门（可绕行）。
## 连通性由 room_graph_validator_v4 三重验证：门图 BFS、寻路网格、楼梯对齐。
##
## 与 v3 的区别：没有 SHELL_RECT、没有主脊/环廊走廊——房间直接门对门连通，
## 像真实集合住宅的有机生长，而不是方格纸上的分区图。

const GENERATOR_VERSION := "room-graph-v4.0"
const PUBLIC_DOOR_W := 1.4
const PRIVATE_DOOR_W := 1.0
const TIER_SIZE := {"large": [9.0, 11.0], "medium": [5.5, 7.0], "small": [4.0, 4.5]}
const BEDROOM_SIZE := [4.5, 4.5]
const HALL_SIZE := [5.0, 5.5]

## 家具高度（渲染层直接用 h_m；材质按 kind 映射）
const KIND_H := {
	"bed": 0.42, "pillow": 0.24, "locker": 1.25, "table": 0.74, "bench": 0.44,
	"chair": 0.5, "shelf": 1.45, "counter": 0.92, "sink": 0.85, "partition": 1.15,
	"column": 2.4, "plant": 0.75, "machine": 1.35, "panel": 1.1, "desk": 0.74,
	"pedestal": 0.95, "crate": 0.6, "bin": 0.55, "rack": 1.1, "board": 1.6,
	"stool": 0.4, "sofa": 0.55, "coffee": 0.38, "cot": 0.45, "mat": 0.05,
}

## 房型构型表：[kind, 相对中心 x(0..1), 相对中心 y, 宽 m, 深 m]
## 镜像变体由 furniture_variant 决定；靠墙布置、避开房中心/门净空/楼梯口。
const FURNITURE := {
	"bedroom": [
		["bed", 0.34, 0.16, 1.9, 0.95], ["pillow", 0.14, 0.14, 0.45, 0.5],
		["locker", 0.87, 0.12, 0.5, 0.5], ["stool", 0.7, 0.82, 0.45, 0.45]],
	"unit_hall_1": [
		["bench", 0.5, 0.85, 1.4, 0.45], ["rack", 0.12, 0.45, 0.45, 1.2],
		["plant", 0.88, 0.12, 0.45, 0.45]],
	"unit_hall_2": [
		["bench", 0.5, 0.85, 1.4, 0.45], ["rack", 0.88, 0.45, 0.45, 1.2],
		["plant", 0.12, 0.12, 0.45, 0.45]],
	"common_court": [
		["table", 0.3, 0.35, 1.8, 0.9], ["bench", 0.3, 0.55, 1.6, 0.4],
		["table", 0.7, 0.68, 1.8, 0.9], ["bench", 0.7, 0.48, 1.6, 0.4],
		["column", 0.22, 0.2, 0.4, 0.4], ["column", 0.78, 0.2, 0.4, 0.4],
		["column", 0.22, 0.8, 0.4, 0.4], ["column", 0.78, 0.8, 0.4, 0.4],
		["partition", 0.5, 0.08, 2.6, 0.25], ["plant", 0.08, 0.5, 0.5, 0.5]],
	"dining_kitchen": [
		["counter", 0.16, 0.2, 2.6, 0.7], ["sink", 0.16, 0.45, 0.8, 0.7],
		["table", 0.66, 0.3, 1.6, 0.9], ["bench", 0.66, 0.52, 1.4, 0.4],
		["table", 0.66, 0.74, 1.6, 0.9], ["crate", 0.9, 0.9, 0.6, 0.6]],
	"lounge": [
		["sofa", 0.28, 0.72, 1.8, 0.7], ["sofa", 0.68, 0.86, 0.7, 1.4],
		["coffee", 0.45, 0.55, 0.9, 0.6], ["plant", 0.88, 0.12, 0.5, 0.5],
		["board", 0.5, 0.08, 1.6, 0.16]],
	"reading": [
		["shelf", 0.22, 0.12, 1.6, 0.4], ["shelf", 0.62, 0.12, 1.6, 0.4],
		["shelf", 0.88, 0.5, 0.4, 1.4], ["chair", 0.28, 0.78, 0.7, 0.7],
		["stool", 0.55, 0.72, 0.45, 0.45]],
	"maker": [
		["table", 0.5, 0.28, 2.2, 0.7], ["rack", 0.14, 0.08, 1.2, 0.3],
		["bin", 0.82, 0.66, 0.6, 0.6], ["bin", 0.35, 0.78, 0.6, 0.6],
		["stool", 0.6, 0.55, 0.45, 0.45]],
	"movement": [
		["mat", 0.35, 0.32, 1.6, 1.0], ["mat", 0.65, 0.68, 1.6, 1.0],
		["rack", 0.9, 0.14, 0.4, 1.2], ["stool", 0.12, 0.85, 0.45, 0.45]],
	"maintenance": [
		["machine", 0.3, 0.28, 1.5, 1.1], ["panel", 0.75, 0.1, 1.4, 0.25],
		["crate", 0.82, 0.72, 0.6, 0.6], ["sink", 0.12, 0.82, 0.6, 0.6]],
	"storage": [
		["shelf", 0.22, 0.3, 0.5, 1.6], ["shelf", 0.22, 0.72, 0.5, 1.6],
		["shelf", 0.58, 0.5, 0.5, 1.6], ["crate", 0.86, 0.82, 0.6, 0.6]],
	"interview_a": [
		["desk", 0.5, 0.32, 1.4, 0.7], ["chair", 0.5, 0.62, 0.45, 0.45],
		["chair", 0.28, 0.72, 0.45, 0.45], ["pedestal", 0.86, 0.14, 0.4, 0.4]],
	"interview_b": [
		["desk", 0.5, 0.35, 1.4, 0.7], ["chair", 0.68, 0.66, 0.45, 0.45],
		["cot", 0.2, 0.75, 0.8, 1.9], ["pedestal", 0.86, 0.12, 0.4, 0.4]],
	"archive": [
		["desk", 0.42, 0.62, 1.4, 0.7], ["shelf", 0.75, 0.18, 1.4, 0.4],
		["chair", 0.24, 0.82, 0.45, 0.45], ["bin", 0.86, 0.75, 0.5, 0.5]],
	"display": [
		["pedestal", 0.3, 0.3, 0.5, 0.5], ["pedestal", 0.62, 0.62, 0.5, 0.5],
		["board", 0.5, 0.1, 2.0, 0.18], ["bench", 0.8, 0.82, 1.2, 0.4]],
}
## 地毯（非阻挡装饰）：[相对 x, 相对 y, 宽, 深]
const RUGS := {
	"lounge": [0.45, 0.68, 2.2, 1.6], "common_court": [0.5, 0.5, 3.0, 2.4],
	"reading": [0.4, 0.75, 1.8, 1.2], "bedroom": [0.55, 0.5, 1.5, 1.1],
	"display": [0.5, 0.5, 2.2, 1.8],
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

var rng := RandomNumberGenerator.new()
var graph: Dictionary = {}
var _rooms: Array = []
var _doors: Array = []
var _obstacles: Array = []
var _decor: Array = []
var _hotspots: Array = []
var _stairs: Array = []
var _nodes: Dictionary = {}
var _edges: Array = []
var _rects: Array = []   # 已占用矩形（全部楼层共用 xz 平面判断：一层与二层允许重叠）
var _f2_rects: Array = []

func generate_versioned(input_seed: int, _include_expansion: bool = false) -> Dictionary:
	rng.seed = input_seed
	_rooms = []
	_doors = []
	_obstacles = []
	_decor = []
	_hotspots = []
	_stairs = []
	_nodes = {}
	_edges = []
	_rects = []
	_f2_rects = []
	graph = {
		"schema": SCHEMA,
		"generator_version": GENERATOR_VERSION,
		"seed_text": str(input_seed),
		"floors": 2,
		"floor_height_m": FLOOR_HEIGHT_M,
		"shell": {"rect": [0.0, 0.0, 1.0, 1.0], "width_m": 0.0, "depth_m": 0.0,
			"wall_thickness_m": WALL_THICKNESS_M, "mode": "free_growth"},
		"navigation": {"cell_m": CELL_M, "agent_radius_m": AGENT_RADIUS_M,
			"diagonal_mode": "never", "floor_indexes": [1, 2]},
		"rooms": [], "doors": [], "corridors": [], "obstacles": [], "hotspots": [],
		"stairs": [], "spawn_anchors": [], "nodes": {}, "edges": [],
		"clusters": [], "open_areas": [],
	}
	_build_floor1()
	_build_floor2()
	_finish()
	return graph

# ───────────────────────── 几何工具 ─────────────────────────

func _q(v: float) -> float:
	return snappedf(v, 0.5)

## rng 版洗牌（Array.shuffle() 用全局随机，会破坏种子确定性）
func _shuf(arr: Array) -> Array:
	var a := arr.duplicate()
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
	return a

func _dims_for(tier: String) -> Vector2:
	var rng_pair: Array = TIER_SIZE.get(tier, TIER_SIZE["medium"])
	var w := _q(rng.randf_range(rng_pair[0], rng_pair[1]))
	var d := _q(rng.randf_range(rng_pair[0], rng_pair[1]))
	return Vector2(w, d)

func _overlaps_any(rect: Rect2, occupied: Array, epsilon := 0.001) -> bool:
	for r in occupied:
		if positive_overlap(rect.grow(-epsilon), (r as Rect2).grow(-epsilon)):
			return true
	return false

## 新矩形与既有矩形的共享边长度（正交贴附时的接触段）
func _contact(a: Rect2, b: Rect2) -> float:
	var touch_x := absf(a.end.x - b.position.x) < 0.01 or absf(b.end.x - a.position.x) < 0.01
	var touch_z := absf(a.end.y - b.position.y) < 0.01 or absf(b.end.y - a.position.y) < 0.01
	if touch_x and not touch_z:
		return maxf(0.0, minf(a.end.y, b.end.y) - maxf(a.position.y, b.position.y))
	if touch_z and not touch_x:
		return maxf(0.0, minf(a.end.x, b.end.x) - maxf(a.position.x, b.position.x))
	return 0.0

## 贴附生长：找一个能放下 (w,d) 的贴边位置。返回 {rect, host_index} 或 {}
func _find_attachment(w: float, d: float, occupied: Array, hosts: Array,
		min_contact := 1.2, max_hosts := 1) -> Dictionary:
	var order := range(hosts.size())
	for attempt in range(3):
		order = _shuf(order)
		for hi in order:
			var hr: Rect2 = hosts[hi]
			# 四条边：北(z-)、南(z+)、西(x-)、东(x+)；沿边滑动多个偏移
			for side in range(4):
				var slides := 6
				var slide_order := range(slides)
				slide_order = _shuf(slide_order)
				for so in slide_order:
					var f := float(so) / float(maxi(slides - 1, 1))
					var rect := Rect2()
					match side:
						0: rect = Rect2(Vector2(_q(hr.position.x + (hr.size.x - w) * f),
							_q(hr.position.y - d)), Vector2(w, d))
						1: rect = Rect2(Vector2(_q(hr.position.x + (hr.size.x - w) * f),
							_q(hr.end.y)), Vector2(w, d))
						2: rect = Rect2(Vector2(_q(hr.position.x - w),
							_q(hr.position.y + (hr.size.y - d) * f)), Vector2(w, d))
						3: rect = Rect2(Vector2(_q(hr.end.x),
							_q(hr.position.y + (hr.size.y - d) * f)), Vector2(w, d))
					if _overlaps_any(rect, occupied):
						continue
					if _contact(rect, hr) < min_contact:
						continue
					# 与"其他"房间的接触数限制（避免一房多邻导致门语义混乱）
					var extra_hosts := 0
					for j in range(hosts.size()):
						if j == hi:
							continue
						if _contact(rect, hosts[j]) >= min_contact:
							extra_hosts += 1
					if extra_hosts > max_hosts:
						continue
					return {"rect": rect, "host": hi}
		# 换 90° 尺寸再试
		var t := w
		w = d
		d = t
	return {}

# ───────────────────────── 一层：公共/许可房自由生长 ─────────────────────────

func _build_floor1() -> void:
	var host_rects: Array = []
	var spec_ids: Array = []
	for i in range(FLOOR1_SPECS.size()):
		spec_ids.append(i)
	# 核心房从原点开始
	var core := FLOOR1_SPECS[0]
	var cd := _dims_for(str(core.tier))
	var core_rect := Rect2(Vector2(0.0, 0.0), cd)
	_place_room(str(core.id), str(core.id), 1, core_rect, str(core.privacy), true, "", "", "")
	host_rects.append(core_rect)
	# 其余按"大→小"顺序贴附生长
	var rest: Array = spec_ids.slice(1)
	var big := []
	var med := []
	var small := []
	for idx in rest:
		var tier := str((FLOOR1_SPECS[idx] as Dictionary).tier)
		if tier == "large":
			big.append(idx)
		elif tier == "medium":
			med.append(idx)
		else:
			small.append(idx)
	big = _shuf(big)
	med = _shuf(med)
	small = _shuf(small)
	for idx in big + med + small:
		var spec: Dictionary = FLOOR1_SPECS[idx]
		var d2 := _dims_for(str(spec.tier))
		var found := _find_attachment(d2.x, d2.y, _rects, host_rects)
		if found.is_empty():
			found = _find_attachment(d2.x, d2.y, _rects, host_rects, 1.2, 2)
		if found.is_empty():
			# 兜底：缩小一档再试
			d2 = Vector2(_q(d2.x * 0.8), _q(d2.y * 0.8))
			found = _find_attachment(d2.x, d2.y, _rects, host_rects, 1.0, 3)
		if found.is_empty():
			continue
		var host_id := _room_id_at(host_rects[int(found.host)])
		_place_room(str(spec.id), str(spec.id), 1, found.rect, str(spec.privacy),
			str(spec.tier) != "small", "", "", host_id)
		host_rects.append(found.rect)
	# 环门：贴在一起但没开门的房间对，概率开"可绕行"门
	var looped := 0
	for i in range(host_rects.size()):
		for j in range(i + 1, host_rects.size()):
			if looped >= 4:
				break
			var ra: Rect2 = host_rects[i]
			var rb: Rect2 = host_rects[j]
			if _contact(ra, rb) < 1.8:
				continue
			if _has_door_between(_room_id_at(ra), _room_id_at(rb)):
				continue
			if rng.randf() < 0.4:
				_door_between(_room_id_at(ra), _room_id_at(rb), ra, rb,
					PUBLIC_DOOR_W, [], true)
				looped += 1

# ───────────────────────── 二层：私域单元围绕楼梯厅生长 ─────────────────────────

func _build_floor2() -> void:
	# 楼梯井：一层 portal 落在中庭与餐厨（都是大公共房），二层 portal 落在两个门槛厅
	var court := _rect_of("common_court", 1)
	var dining := _rect_of("dining_kitchen", 1)
	var hall_rects: Array = []
	var host_rects: Array = []
	for si in range(2):
		var base := court if si == 0 else dining
		if base.size.x <= 0.0:
			base = court
		var hall_rect := Rect2(Vector2(_q(base.position.x + 0.5), _q(base.position.y + 0.5)),
			Vector2(HALL_SIZE[0], HALL_SIZE[1]))
		var hid := "unit_hall_%d" % (si + 1)
		_place_room(hid, hid, 2, hall_rect, "threshold", false, "", hid, "")
		hall_rects.append(hall_rect)
		host_rects.append(hall_rect)
		_stairs.append({
			"id": "stair_%d" % (si + 1),
			"footprint": rect_array(Rect2(hall_rect.position + Vector2(0.4, 0.4), Vector2(2.0, 2.0))),
			"portals": [
				{"floor": 1, "room_id": _room_id_at(base),
					"rect": rect_array(Rect2(base.position + Vector2(0.6, 0.6), Vector2(1.6, 1.6)))},
				{"floor": 2, "room_id": hid,
					"rect": rect_array(Rect2(hall_rect.position + Vector2(0.5, 0.5), Vector2(1.6, 1.6)))},
			],
		})
	# 4 组单元 × 2 卧室：先贴大厅，贴不到就贴任何已建二层房
	var bedrooms := []
	for u in range(1, 5):
		for b in range(2):
			bedrooms.append("resident_%02d" % ((u - 1) * 2 + b + 1))
	var bi := 0
	var guard := 0
	while bi < bedrooms.size() and guard < 60:
		guard += 1
		var unit := "unit_%02d" % ((bi / 2) + 1)
		var hi_idx := bi % hall_rects.size()
		var anchor: Rect2 = hall_rects[hi_idx]
		var host_id := "unit_hall_%d" % (hi_idx + 1)
		var bd := Vector2(BEDROOM_SIZE[0], BEDROOM_SIZE[1])
		var found := _find_attachment(bd.x, bd.y, _f2_rects, [anchor])
		if found.is_empty():
			var hosts_all: Array = host_rects.duplicate()
			found = _find_attachment(bd.x, bd.y, _f2_rects, hosts_all)
			if not found.is_empty():
				host_id = _room_id_at(hosts_all[int(found.host)])
		if found.is_empty():
			bi += 1
			continue
		var rid := "bedroom_%02d" % (bi + 1)
		_place_room(rid, "bedroom", 2, found.rect, "private", false,
			str(bedrooms[bi]), unit, host_id, [unit, str(bedrooms[bi])])
		host_rects.append(found.rect)
		bi += 1
	# 二层环门：贴在一起但没开门的对（结构回环；钥匙=双方单元）
	for i in range(host_rects.size()):
		for j in range(i + 1, host_rects.size()):
			var ra2: Rect2 = host_rects[i]
			var rb2: Rect2 = host_rects[j]
			if _contact(ra2, rb2) < 1.8:
				continue
			var ida := _room_id_at(ra2)
			var idb := _room_id_at(rb2)
			if ida == "" or idb == "" or _has_door_between(ida, idb):
				continue
			if rng.randf() < 0.5:
				_door_between(ida, idb, ra2, rb2, PRIVATE_DOOR_W, [], false)

# ───────────────────────── 记录与收尾 ─────────────────────────

func _place_room(id: String, archetype: String, floor_index: int, rect: Rect2,
		privacy: String, major: bool, owner: String, unit: String,
		approach: String, access: Array = []) -> void:
	var label := str(TEMPLATE_LABELS.get(archetype, ""))
	if label == "":
		label = "居民私室" if privacy == "private" else ("共享前厅 / 门槛" if privacy == "threshold" else id)
	var door_w := PRIVATE_DOOR_W if privacy == "private" else PUBLIC_DOOR_W
	var record := {
		"id": id, "archetype": archetype, "label": label, "floor": floor_index,
		"rect": rect_array(rect), "position": position_array(rect.get_center()),
		"size": [rect.size.x, rect.size.y], "area_m2": snappedf(rect.size.x * rect.size.y, 0.01),
		"privacy": privacy, "major": major, "owner_id": owner, "unit_id": unit,
		"doors": [], "door_ids": [], "door_wall": "", "approach_node": approach,
		"cluster_id": unit, "furniture_variant": rng.randi_range(0, 3),
		"clearance": {"door_m": door_w, "turn_diameter_m": 1.5,
			"capacity": 8 if privacy == "threshold" else (6 if archetype == "common_court" else 2)},
	}
	_rooms.append(record)
	if floor_index == 1:
		_rects.append(rect)
	else:
		_f2_rects.append(rect)
	var node_kind := "private_room" if privacy == "private" else ("threshold" if privacy == "threshold" else ("permission_room" if privacy == "permission" else "room"))
	_nodes[id] = {"id": id, "kind": node_kind, "floor": floor_index,
		"position": position_array(rect.get_center()), "room": true, "room_id": id,
		"privacy": privacy, "major": major, "owner_id": owner, "unit_id": unit,
		"rect": rect_array(rect)}
	var keys: Array = access.duplicate()
	if privacy == "private":
		keys = [unit, owner]
	elif privacy == "threshold":
		keys = [unit]
	elif privacy == "permission":
		keys = [id]
	if approach != "":
		var ar := _rect_of(approach, floor_index)
		if ar.size.x > 0.0:
			_door_between(id, approach, rect, ar, door_w, keys, privacy == "public")

func _room_by_id(id: String) -> Dictionary:
	for r in _rooms:
		if str((r as Dictionary).get("id", "")) == id:
			return r
	return {}

func _rect_of(id: String, floor_index: int) -> Rect2:
	var r := _room_by_id(id)
	if r.is_empty() or int(r.floor) != floor_index:
		return Rect2()
	return as_rect(r.get("rect", []))

func _room_id_at(rect: Rect2) -> String:
	for r in _rooms:
		if as_rect((r as Dictionary).get("rect", [])) == rect:
			return str((r as Dictionary).get("id", ""))
	return ""

func _has_door_between(a: String, b: String) -> bool:
	for d in _doors:
		var dd: Dictionary = d
		var ids := [str(dd.get("room_id", "")), str(dd.get("a", ""))]
		if ids.has(a) and ids.has(b):
			return true
	return false

## 门开在两个矩形共享边的重叠段中部
func _door_between(a: String, b: String, ra: Rect2, rb: Rect2, width: float,
		keys: Array, is_public: bool) -> void:
	var center := Vector2.ZERO
	var horiz := false
	if absf(ra.end.x - rb.position.x) < 0.01 or absf(rb.end.x - ra.position.x) < 0.01:
		horiz = true
		var lo := maxf(ra.position.y, rb.position.y)
		var hi := minf(ra.end.y, rb.end.y)
		center = Vector2(ra.end.x if absf(ra.end.x - rb.position.x) < 0.01 else ra.position.x,
			(lo + hi) * 0.5)
	else:
		var lo2 := maxf(ra.position.x, rb.position.x)
		var hi2 := minf(ra.end.x, rb.end.x)
		center = Vector2((lo2 + hi2) * 0.5,
			ra.end.y if absf(ra.end.y - rb.position.y) < 0.01 else ra.position.y)
	var wall_rect := Rect2(center - Vector2(width * 0.5, WALL_THICKNESS_M * 0.5),
		Vector2(width, WALL_THICKNESS_M)) if horiz else \
		Rect2(center - Vector2(WALL_THICKNESS_M * 0.5, width * 0.5),
		Vector2(WALL_THICKNESS_M, width))
	# 净空要足够厚：build_grid 会 grow(-agent) 后仍要 ≥1 格才真开门洞
	var clear_rect := wall_rect.grow(AGENT_RADIUS_M + 0.45)
	var did := "door_%s__%s" % [a, b]
	# "rect" 必须是可通过 grow(-agent) 的通行净空（build_grid 靠它开门洞）；
	# 真正的薄墙体放在 wall_rect，渲染层用
	var door := {"id": did, "room_id": a, "a": b, "floor": int(_room_by_id(a).get("floor", 1)),
		"wall": "n" if horiz else "w", "width_m": width,
		"rect": rect_array(clear_rect), "wall_rect": rect_array(wall_rect),
		"access_keys": keys, "public": is_public}
	_doors.append(door)
	for rid in [a, b]:
		var rec := _room_by_id(rid)
		if not rec.is_empty():
			rec.doors.append(door.duplicate(true))
			rec.door_ids.append(did)
	_edges.append({"id": did, "a": a, "b": b, "kind": "door", "public": is_public,
		"access_keys": keys, "floor": door.floor})

func _finish() -> void:
	# 热点：每房一个（中心 + 变体偏移），供游戏岗位/交互使用
	for r in _rooms:
		var room: Dictionary = r
		var rect := as_rect(room.get("rect", []))
		var off := Vector2(rng.randf_range(-0.25, 0.25) * rect.size.x,
			rng.randf_range(-0.25, 0.25) * rect.size.y)
		_hotspots.append({"id": "hotspot_%s" % str(room.id), "floor": int(room.floor),
			"room_id": str(room.id), "position": position_array(rect.get_center() + off),
			"kind": str(room.archetype), "public": str(room.privacy) == "public"})
	# 构型家具：按房型表布置（镜像变体），避开房中心/门净空/楼梯口；
	# 另加地毯与门-门动线带（非阻挡装饰）
	_decor = []
	for r in _rooms:
		var room2: Dictionary = r
		var rect2 := as_rect(room2.get("rect", []))
		var arch2 := str(room2.get("archetype", ""))
		var set: Array = FURNITURE.get(arch2, [])
		for fi in range(set.size()):
			var piece: Array = set[fi]
			var kind := str(piece[0])
			var pw: float = float(piece[3])
			var pd: float = float(piece[4])
			if rect2.size.x < pw + 0.7 or rect2.size.y < pd + 0.7:
				continue
			var placed: Rect2 = _place_piece(rect2, room2, Vector2(float(piece[1]), float(piece[2])),
				Vector2(pw, pd))
			if placed.size.x <= 0.0:
				continue
			var block: Rect2 = placed
			if kind == "mat":
				# 体操垫不挡路：进装饰层
				_decor.append({"floor": int(room2.floor), "room_id": str(room2.id),
					"rect": rect_array(block), "kind": "mat"})
				continue
			_obstacles.append({"id": "ob_%s_%d" % [str(room2.id), fi],
				"floor": int(room2.floor), "room_id": str(room2.id),
				"rect": rect_array(block), "kind": kind,
				"h_m": float(KIND_H.get(kind, 0.8))})
		# 地毯
		if RUGS.has(arch2):
			var rg: Array = RUGS[arch2]
			var rw: float = minf(float(rg[2]), rect2.size.x - 1.0)
			var rd: float = minf(float(rg[3]), rect2.size.y - 1.0)
			if rw > 0.8 and rd > 0.8:
				var rc := rect2.position + Vector2(float(rg[0]) * rect2.size.x,
					float(rg[1]) * rect2.size.y)
				_decor.append({"floor": int(room2.floor), "room_id": str(room2.id),
					"rect": rect_array(Rect2(rc - Vector2(rw, rd) * 0.5, Vector2(rw, rd))),
					"kind": "rug"})
	# 门-门动线带：每房在门对之间铺一条窄带（节奏感；非阻挡）
	for r in _rooms:
		var room3: Dictionary = r
		var ds: Array = room3.get("doors", [])
		if ds.size() < 2:
			continue
		var rect3 := as_rect(room3.get("rect", []))
		var c0: Rect2 = as_rect((ds[0] as Dictionary).get("rect", []))
		var c1: Rect2 = as_rect((ds[1] as Dictionary).get("rect", []))
		var p0 := c0.get_center()
		var p1 := c1.get_center()
		var mid := Vector2(p0.x, p1.y)
		_add_band(room3, rect3, p0, mid)
		_add_band(room3, rect3, mid, p1)
	# 出生点：卧室优先，不足则门槛厅
	var spawn_rooms: Array = []
	for r in _rooms:
		if str((r as Dictionary).get("privacy", "")) == "private":
			spawn_rooms.append(r)
	for i in range(RESIDENT_COUNT):
		var target_room: Dictionary = spawn_rooms[i % maxi(spawn_rooms.size(), 1)] \
			if not spawn_rooms.is_empty() else _room_by_id("common_court")
		if target_room.is_empty():
			continue
		graph.spawn_anchors.append({"resident_id": "resident_%02d" % (i + 1),
			"room_id": str(target_room.get("id", "")), "floor": int(target_room.get("floor", 2)),
			"position": target_room.get("position", [0.0, 0.0])})
	# shell = 内容包围盒 + 2m（网格区域用，不是墙）
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for r in _rooms:
		var rect4 := as_rect((r as Dictionary).get("rect", []))
		lo = Vector2(minf(lo.x, rect4.position.x), minf(lo.y, rect4.position.y))
		hi = Vector2(maxf(hi.x, rect4.end.x), maxf(hi.y, rect4.end.y))
	var shell_rect := Rect2(lo - Vector2(2.0, 2.0), (hi - lo) + Vector2(4.0, 4.0))
	graph.shell = {"rect": rect_array(shell_rect), "width_m": shell_rect.size.x,
		"depth_m": shell_rect.size.y, "wall_thickness_m": WALL_THICKNESS_M,
		"mode": "free_growth"}
	graph.rooms = _rooms
	graph.doors = _doors
	graph.obstacles = _obstacles
	graph.decor = _decor
	graph.hotspots = _hotspots
	graph.stairs = _stairs
	graph.nodes = _nodes
	graph.edges = _edges
	graph.major_room_count = _rooms.size()
	graph.diagnostics = []

func _add_band(room: Dictionary, bounds: Rect2, a: Vector2, b: Vector2) -> void:
	if a.distance_to(b) < 0.6:
		return
	var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y))
	var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y))
	var wide := hi.x - lo.x > hi.y - lo.y
	var rect := Rect2(Vector2(lo.x, (lo.y + hi.y) * 0.5 - 0.28) if wide
		else Vector2((lo.x + hi.x) * 0.5 - 0.28, lo.y),
		Vector2(hi.x - lo.x, 0.56) if wide else Vector2(0.56, hi.y - lo.y))
	rect = rect.intersection(bounds.grow(-0.12))
	if rect.size.x < 0.4 or rect.size.y < 0.4:
		return
	_decor.append({"floor": int(room.floor), "room_id": str(room.id),
		"rect": rect_array(rect), "kind": "band"})

func _hits_door_or_stair(block: Rect2, rect2: Rect2, room2: Dictionary) -> bool:
	for d in _doors:
		var dd: Dictionary = d
		if int(dd.get("floor", 0)) != int(room2.floor):
			continue
		if positive_overlap(block.grow(0.15), as_rect(dd.get("rect", []))):
			return true
	for st in _stairs:
		for portal in (st as Dictionary).get("portals", []):
			var pd: Dictionary = portal
			if int(pd.get("floor", 0)) != int(room2.floor):
				continue
			if positive_overlap(block.grow(0.15), as_rect(pd.get("rect", []))):
				return true
	return false

## 门→房心的 L 形动线（宽 1.1m）必须留给走路：家具（含固化 grow 扩张）不得压线
func _hits_corridor(block: Rect2, rect: Rect2, room2: Dictionary) -> bool:
	var cc := rect.get_center()
	var pad := block.grow(0.3)
	for d in (room2.get("doors", []) as Array):
		var dc: Vector2 = as_rect((d as Dictionary).get("rect", [])).get_center()
		var vert := Rect2(dc.x - 0.55, minf(dc.y, cc.y), 1.1, absf(cc.y - dc.y))
		var horz := Rect2(minf(dc.x, cc.x), cc.y - 0.55, absf(cc.x - dc.x), 1.1)
		if positive_overlap(pad, vert) or positive_overlap(pad, horz):
			return true
	return false

## 单件家具落位：期望位（镜像）优先，退让到四边中点/四角锚点；
## 必须满足：贴墙不越界、不压房中心、不压门净空与楼梯口、不压门动线。
func _place_piece(rect: Rect2, room2: Dictionary, rel: Vector2, size: Vector2) -> Rect2:
	var cc := rect.get_center()
	var variant := int(room2.get("furniture_variant", 0))
	var rx := 1.0 - rel.x if variant & 1 == 1 else rel.x
	var ry := 1.0 - rel.y if variant & 2 == 2 else rel.y
	var want := Vector2(rx * rect.size.x, ry * rect.size.y)
	var pts: Array = [want,
		Vector2(rect.size.x * 0.5, rect.size.y * 0.16), Vector2(rect.size.x * 0.5, rect.size.y * 0.84),
		Vector2(rect.size.x * 0.16, rect.size.y * 0.5), Vector2(rect.size.x * 0.84, rect.size.y * 0.5),
		Vector2(rect.size.x * 0.16, rect.size.y * 0.16), Vector2(rect.size.x * 0.84, rect.size.y * 0.16),
		Vector2(rect.size.x * 0.16, rect.size.y * 0.84), Vector2(rect.size.x * 0.84, rect.size.y * 0.84)]
	pts.sort_custom(func(a, b): return (a as Vector2).distance_to(want) < (b as Vector2).distance_to(want))
	for pt in pts:
		var center := rect.position + pt as Vector2
		var block := Rect2(center - size * 0.5, size)
		if not rect.grow(-0.18).encloses(block):
			continue
		if block.grow(0.6).has_point(cc):
			continue
		if _hits_door_or_stair(block, rect, room2):
			continue
		if _hits_corridor(block, rect, room2):
			continue
		return block
	return Rect2()


