extends "res://building_room_graph.gd"
## room-graph-v3.0 — 分区组团骨架 + 约束求解。
##
## 拓扑：每层 3–5 个组团（Seed 决定）。一层用「主脊 + 双 lane」形成可绕行回环，
##       组团 = lane 上的开敞核心 + 2–4 间功能房；二层 = 外周环廊 + 4 组私域单元。
## 尺寸：大 60–100 m² / 中 25–40 m² / 小 12–18 m²。

const GENERATOR_VERSION := "room-graph-v3.0"
const PUBLIC_DOOR_W := 1.4
const PRIVATE_DOOR_W := 1.0
const SPUR_W := 3.0
const SPINE_W := 4.0
const RING_W := 3.0
const TIER_AREA := {"large": [60.0, 100.0], "medium": [25.0, 40.0], "small": [12.0, 18.0]}

const FLOOR1_SPECS := [
 {"id": "dining_kitchen", "tier": "large", "privacy": "public"},
 {"id": "common_court", "tier": "large", "privacy": "public"},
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
var _hotspots: Array = []
var _nodes: Dictionary = {}
var _edges: Array = []
var _corridors: Array = []
var _clusters: Array = []
var _open_areas: Array = []
var _band_plan: Dictionary = {}
var _overflow_specs: Array = []

func generate_versioned(input_seed: int, include_expansion: bool = false) -> Dictionary:
 rng.seed = input_seed
 _rooms = []
 _doors = []
 _obstacles = []
 _hotspots = []
 _nodes = {}
 _edges = []
 _corridors = []
 _clusters = []
 _open_areas = []
 graph = {
  "schema": SCHEMA,
  "generator_version": GENERATOR_VERSION,
  "seed_text": str(input_seed),
  "floors": 2,
  "floor_height_m": FLOOR_HEIGHT_M,
  "shell": {"rect": SHELL_RECT.duplicate(), "width_m": 48.0, "depth_m": 40.0, "wall_thickness_m": WALL_THICKNESS_M},
  "rooms": [], "rooms_manifest": [], "doors": [], "corridors": [], "stairs": [], "obstacles": [],
  "hotspots": [], "observer": {}, "clusters": [], "open_areas": [],
  "nodes": {}, "edges": [], "spawn_anchors": [],
  "navigation": {"cell_m": CELL_M, "agent_radius_m": AGENT_RADIUS_M, "diagonal_mode": "never", "floor_indexes": [1, 2]},
  "constraints": {
   "major_room_count": ROOM_COUNT,
   "resident_count": RESIDENT_COUNT,
   "public_stair_count": 2,
   "private_room_public_reachable": false,
   "corridor_clearance_m": SPUR_W,
   "cluster_count_range": [3, 5],
   "tier_area": TIER_AREA,
   "corridor_two_edge_connected": true,
  },
  "alterations": [],
 }
 _build_floor1()
 _build_floor2()
 _make_stairs()
 _build_floor_links()
 _make_hotspots()
 _make_observer_station()
 _make_spawn_anchors()
 _make_furniture()
 graph.rooms = _rooms.duplicate(true)
 graph.rooms_manifest = _rooms.duplicate(true)
 graph.doors = _doors.duplicate(true)
 graph.corridors = _corridors.duplicate(true)
 graph.obstacles = _obstacles.duplicate(true)
 graph.clusters = _clusters.duplicate(true)
 graph.open_areas = _open_areas.duplicate(true)
 graph.nodes = _nodes.duplicate(true)
 graph.edges = _edges.duplicate(true)
 graph.hotspots = _hotspots.duplicate(true)
 graph.major_room_count = _count_major()
 graph.resident_count = RESIDENT_COUNT
 _snap_hotspots()
 graph.hotspots = _hotspots.duplicate(true)
 graph.stations = graph.hotspots.duplicate(true)
 graph.expansion = {
  "status": "preview_only" if include_expansion else "locked_until_event",
  "type": "furniture_reconfiguration",
  "topology_changed": false,
  "requires_confirmation": include_expansion,
  "route_revalidation_required": true,
 }
 var validator = preload("res://room_graph_validator_v3.gd").new()
 graph.validation = validator.validate(graph)
 graph.valid = graph.validation.is_empty()
 graph.route_summary = validator.route_summary(graph)
 return graph.duplicate(true)

func generate(input_seed: int, include_expansion: bool = false) -> Dictionary:
 return generate_versioned(input_seed, include_expansion)

func _count_major() -> int:
 var n := 0
 for r in _rooms:
  if bool(r.major):
   n += 1
 return n

func _shuffle(arr: Array) -> void:
 for i in range(arr.size() - 1, 0, -1):
  var j := rng.randi_range(0, i)
  var tmp = arr[i]
  arr[i] = arr[j]
  arr[j] = tmp

func _new_node(id: String, kind: String, floor_index: int, pos: Vector2, extra: Dictionary = {}) -> void:
 var record = {"id": id, "kind": kind, "floor": floor_index, "position": position_array(pos),
  "elevation": float(floor_index - 1) * FLOOR_HEIGHT_M, "room": false}
 for k in extra:
  record[k] = extra[k]
 _nodes[id] = record

func _new_edge(id: String, a: String, b: String, kind: String, is_public: bool, access: Array = [], extra: Dictionary = {}) -> void:
 var record = {"id": id, "a": a, "b": b, "kind": kind, "public": is_public,
  "access_keys": access.duplicate(), "route_class": "public" if is_public else "permission"}
 for k in extra:
  record[k] = extra[k]
 _edges.append(record)

func _add_corridor(id: String, floor_index: int, rect: Rect2, kind: String) -> void:
 _corridors.append({"id": id, "floor": floor_index, "rect": rect_array(rect), "kind": kind, "public": true})
 _new_node(id, "public_corridor", floor_index, rect.get_center(),
  {"rect": rect_array(rect), "clear_m": minf(rect.size.x, rect.size.y)})

# ───────── 一层：主脊 + 双 lane + 端部连接，形成可绕行回环 ─────────

func _build_floor1() -> void:
 # 骨架：spine(y -2..2) + 两条 lane + 两条横向 cross 廊 + 两端 link
 # 北侧：lane y2..6 · rowA y6..13 · cross y13..16 · rowB y16..20
 # 南侧：镜像
 var spine := Rect2(-20.0, -2.0, 40.0, 4.0)
 _add_corridor("spine", 1, spine, "spine")

 var north_lane := Rect2(-20.0, 2.0, 40.0, 4.0)
 var south_lane := Rect2(-20.0, -6.0, 40.0, 4.0)
 _add_corridor("lane_north", 1, north_lane, "lane")
 _add_corridor("lane_south", 1, south_lane, "lane")

 # 分带几何由 Seed 决定，横廊位置与两排深度都会变
 _make_band_plan()
 var north_cross: Rect2 = _row_corridor(true, "B")
 var south_cross: Rect2 = _row_corridor(false, "B")
 _add_corridor("cross_north", 1, north_cross, "cross")
 _add_corridor("cross_south", 1, south_cross, "cross")

 var west_link := Rect2(-20.0, -6.0, 3.0, 26.0)
 var east_link := Rect2(17.0, -6.0, 3.0, 26.0)
 _add_corridor("link_west", 1, west_link, "link")
 _add_corridor("link_east", 1, east_link, "link")

 # 竖向连接：每条 lane / cross 都接到两端 link
 for item in [
  ["gate_west_spine", "link_west", "spine"],
  ["gate_east_spine", "link_east", "spine"],
  ["gate_west_ln", "link_west", "lane_north"],
  ["gate_east_ln", "link_east", "lane_north"],
  ["gate_west_ls", "link_west", "lane_south"],
  ["gate_east_ls", "link_east", "lane_south"],
  ["gate_west_cn", "link_west", "cross_north"],
  ["gate_east_cn", "link_east", "cross_north"],
  ["gate_west_cs", "link_west", "cross_south"],
  ["gate_east_cs", "link_east", "cross_south"],
 ]:
  _new_edge(str(item[0]), str(item[1]), str(item[2]), "public_corridor", true, [], {"floor": 1, "clear_m": 3.0})

 # 组团核心 = lane 上的开敞放大区（公共，不算房间）
 var cluster_count: int = rng.randi_range(3, 5)
 var north_clusters: int = int(ceil(float(cluster_count) * 0.5))
 var south_clusters: int = cluster_count - north_clusters
 var cluster_index := 0
 for side_count in [[true, north_clusters], [false, south_clusters]]:
  var north: bool = bool(side_count[0])
  var count: int = int(side_count[1])
  for k in range(count):
   var cid := "cluster_f1_%02d" % (cluster_index + 1)
   var seg: float = 40.0 / float(count)
   var cx: float = -20.0 + seg * (float(k) + 0.5)
   var core_w: float = clampf(seg * 0.55, 5.0, 8.0)
   var lane_y: float = 2.0 if north else -6.0
   var core := Rect2(cx - core_w * 0.5, lane_y - 1.0, core_w, 6.0)
   if not north:
    core = Rect2(cx - core_w * 0.5, lane_y - 1.0, core_w, 6.0)
   _add_corridor(str(cid) + "_core", 1, core, "core")
   _new_edge("%s_core_link" % cid, "lane_north" if north else "lane_south", str(cid) + "_core",
    "public_corridor", true, [], {"floor": 1, "clear_m": minf(core.size.x, core.size.y)})
   _open_areas.append({"id": str(cid) + "_core", "floor": 1,
    "cluster_id": cid, "rect": rect_array(core), "kind": "cluster_core"})
   _clusters.append({"id": cid, "floor": 1, "rect": rect_array(core), "side": "north" if north else "south",
    "hall_id": str(cid) + "_core", "room_ids": [], "core_rect": rect_array(core)})
   cluster_index += 1

 # 房间分配：大房→rowA，小房→rowB，中房两侧均摊
 var specs: Array = FLOOR1_SPECS.duplicate(true)
 _shuffle(specs)
 var row_a_north: Array = []
 var row_a_south: Array = []
 var row_b_north: Array = []
 var row_b_south: Array = []
 for spec in specs:
  var tier := str(spec.tier)
  if tier == "large":
   if row_a_north.size() <= row_a_south.size():
    row_a_north.append(spec)
   else:
    row_a_south.append(spec)
  elif tier == "small":
   if row_b_north.size() <= row_b_south.size():
    row_b_north.append(spec)
   else:
    row_b_south.append(spec)
  else:
   if row_a_north.size() + row_b_north.size() <= row_a_south.size() + row_b_south.size():
    if row_a_north.size() <= row_b_north.size():
     row_a_north.append(spec)
    else:
     row_b_north.append(spec)
   else:
    if row_a_south.size() <= row_b_south.size():
     row_a_south.append(spec)
    else:
     row_b_south.append(spec)

 _pack_row(row_a_north, true, "A")
 _pack_row(row_b_north, true, "B")
 _pack_row(row_a_south, false, "A")
 _pack_row(row_b_south, false, "B")

 # 排内放不下的房（本排深度不足）改放整侧带，绝不丢弃
 var overflow: Array = _overflow_specs.duplicate()
 _overflow_specs.clear()
 for spec in overflow:
  _place_in_side_band(spec)

## 分带几何由 Seed 决定：两排的深度、横廊位置都随 Seed 变。
## 这样房间在宽度和深度两个方向都有变化，而不是只有宽度在动。
func _make_band_plan() -> void:
 _band_plan = {}
 for north in [true, false]:
  # 该侧可用总深：从 lane 外沿到外墙
  var lane_edge: float = (SPINE_W * 0.5 + SPUR_W) if north else (-SPINE_W * 0.5 - SPUR_W)
  var outer: float = 20.0 if north else -20.0
  var usable: float = absf(outer - lane_edge) - 1.0
  # 横廊宽度 2.5–3.5，位置在可用深度的 30%–62% 处
  var cross_w: float = rng.randf_range(3.0, 3.6)
  var split: float = rng.randf_range(0.30, 0.62)
  var row_a_d: float = floorf(usable * split * 2.0) / 2.0
  var row_b_d: float = floorf((usable - row_a_d - cross_w) * 2.0) / 2.0
  # 两排都不能太薄
  if row_a_d < 4.5:
   row_a_d = 4.5
   row_b_d = floorf((usable - row_a_d - cross_w) * 2.0) / 2.0
  if row_b_d < 4.0:
   row_b_d = 4.0
   row_a_d = floorf((usable - row_b_d - cross_w) * 2.0) / 2.0
  # 两排都放不下时压缩横廊（横廊不能低于 2.6）
  var need: float = row_a_d + row_b_d + 2.6
  if need > usable:
   cross_w = maxf(2.6, usable - row_a_d - row_b_d)
   if row_a_d + row_b_d + cross_w > usable:
    row_a_d = floorf((usable - row_b_d - cross_w) * 2.0) / 2.0
  # 房间带宽度也随 Seed 收放（两侧留 0.5–2.0 m）
  var inset: float = rng.randf_range(0.5, 2.0)
  var band_w: float = 40.0 - inset * 2.0
  var band_x: float = -20.0 + inset
  var north_half := {"band_x": band_x, "band_w": band_w, "cross_w": cross_w,
   "row_a_d": row_a_d, "row_b_d": row_b_d, "lane_edge": lane_edge, "outer": outer}
  _band_plan[north] = north_half

func _row_band(north: bool, row: String) -> Rect2:
 var plan: Dictionary = _band_plan.get(north, {})
 if plan.is_empty():
  return Rect2()
 var band_x: float = float(plan.band_x)
 var band_w: float = float(plan.band_w)
 var lane_edge: float = float(plan.lane_edge)
 var cross_w: float = float(plan.cross_w)
 var row_a_d: float = float(plan.row_a_d)
 var row_b_d: float = float(plan.row_b_d)
 if north:
  if row == "A":
   return Rect2(band_x, lane_edge + 0.5, band_w, row_a_d)
  # row B 贴外墙
  return Rect2(band_x, 20.0 - 0.5 - row_b_d, band_w, row_b_d)
 if row == "A":
  return Rect2(band_x, lane_edge - 0.5 - row_a_d, band_w, row_a_d)
 return Rect2(band_x, -20.0 + 0.5, band_w, row_b_d)

func _row_corridor(north: bool, row: String) -> Rect2:
 ## 横廊/纵廊的实际矩形，也随分带计划走
 var plan: Dictionary = _band_plan.get(north, {})
 if plan.is_empty():
  return Rect2()
 var lane_edge: float = float(plan.lane_edge)
 var cross_w: float = float(plan.cross_w)
 var row_a_d: float = float(plan.row_a_d)
 if north:
  return Rect2(-20.0, lane_edge + row_a_d + 0.25, 40.0, cross_w)
 return Rect2(-20.0, lane_edge - row_a_d - 0.25 - cross_w, 40.0, cross_w)


## 整侧带：从 lane 外沿到外墙的整片区域（宽 39，两端留 0.5）
func _side_band(side: String) -> Rect2:
 if side == "north":
  var z0: float = SPINE_W * 0.5 + SPUR_W + 0.5
  return Rect2(-19.5, z0, 39.0, 20.0 - z0 - 0.5)
 var z1: float = -SPINE_W * 0.5 - SPUR_W - 0.5
 return Rect2(-19.5, -19.5, 39.0, z1 + 19.5)
## 排内放不下时：在半层范围内做矩形装箱搜索，找一个能容纳该档位面积的最大空位。
## 用 0.5 m 栅格扫描（与生成的取整精度一致），比随机试探可靠得多。
func _place_in_side_band(spec: Dictionary) -> bool:
 var tier_name := str(spec.tier)
 var tier_range: Array = TIER_AREA[tier_name]
 var lo: float = float(tier_range[0])
 var hi: float = float(tier_range[1])
 var GRID := 0.5
 # 大房允许跨走廊：可用范围扩大到整层，但障碍里仍包含走廊，
 # 所以只有当两排之间的走廊被切开时才可能放下——这是有意的：
 # 大房必须自己占掉一段走廊，成为「穿过它才能到别处」的公共空间。
 var layer := Rect2(-19.5, -19.5, 39.0, 39.0)
 var allow_corridor_take := str(spec.tier) == "large"
 # 障碍：已放置房间、核心、走廊
 var blocked: Array = []
 for r in _rooms:
  if int(r.get("floor", 0)) == 1:
   blocked.append(as_rect(r.rect).grow(0.3))
 for c in _clusters:
  if int(c.get("floor", 0)) != 1:
   continue
  if c.has("core_rect"):
   var cr := as_rect(c.core_rect)
   if cr.size.x > 0.0:
    blocked.append(cr.grow(0.3))
 for cor in _corridors:
  if int(cor.get("floor", 0)) != 1:
   continue
  # 大房可以把走廊算作可占空间（代价是切断了那条走廊）
  if allow_corridor_take and str(cor.get("kind", "")) in ["cross", "lane"]:
   continue
  blocked.append(as_rect(cor.rect).grow(0.3))
 # 栅格化占用
 var nx := int(floor(layer.size.x / GRID))
 var ny := int(floor(layer.size.y / GRID))
 if nx <= 0 or ny <= 0:
  return false
 var grid: Array = []
 grid.resize(nx * ny)
 for i in range(nx * ny):
  grid[i] = 0
 for b in blocked:
  var br: Rect2 = b
  var ix0: int = int(floor((br.position.x - layer.position.x) / GRID))
  var ix1: int = int(ceil((br.end.x - layer.position.x) / GRID))
  var iy0: int = int(floor((br.position.y - layer.position.y) / GRID))
  var iy1: int = int(ceil((br.end.y - layer.position.y) / GRID))
  for iy in range(maxi(0, iy0), mini(ny, iy1)):
   for ix in range(maxi(0, ix0), mini(nx, ix1)):
    grid[iy * nx + ix] = 1
 # 用直方图法找最大空矩形
 var heights: Array = []
 heights.resize(nx)
 for i in range(nx):
  heights[i] = 0
 var best_area := 0.0
 var best_rect := Rect2()
 for iy in range(ny):
  for ix in range(nx):
   if grid[iy * nx + ix] == 1:
    heights[ix] = 0
   else:
    heights[ix] = int(heights[ix]) + 1
  # 对这一行求最大矩形
  var stack: Array = []
  for ix in range(nx + 1):
   var h: int = 0 if ix == nx else int(heights[ix])
   while not stack.is_empty() and int(stack[stack.size() - 1].h) >= h:
    var top: Dictionary = stack.pop_back()
    var start_ix: int = 0 if stack.is_empty() else int(stack[stack.size() - 1].ix) + 1
    var width_cells: int = ix - start_ix
    var area := float(width_cells) * float(top.h) * GRID * GRID
    if area > best_area:
     var w: float = float(width_cells) * GRID
     var d: float = float(top.h) * GRID
     var rx: float = layer.position.x + float(start_ix) * GRID
     var ry: float = layer.position.y + float(iy - int(top.h) + 1) * GRID
     best_area = area
     best_rect = Rect2(rx, ry, w, d)
   stack.append({"ix": ix, "h": h})
  if iy > 0 and best_area >= lo:
   pass
 if best_area < lo * 0.94:
  return false
 # 从最大空矩形里裁出符合档位的子矩形（取面积上限内最大的）
 var w := floorf(minf(best_rect.size.x, sqrt(hi * 1.6)) * 2.0) / 2.0
 var d := floorf(minf(best_rect.size.y, hi / maxf(w, 0.5)) * 2.0) / 2.0
 var area := w * d
 if area < lo * 0.94:
  d = floorf(minf(best_rect.size.y, lo / maxf(w, 0.5)) * 2.0) / 2.0
  area = w * d
 if area < lo * 0.94 or area > hi * 1.06:
  return false
 # 放在空矩形的靠走廊一侧（north 侧贴下沿，south 侧贴上沿）
 var rect := Rect2(best_rect.position.x, best_rect.position.y, w, d)
 if not contains_rect(best_rect, rect):
  rect = Rect2(best_rect.position.x, best_rect.position.y, best_rect.size.x, best_rect.size.y)
  if rect.size.x * rect.size.y < lo * 0.94:
   return false
 var keys: Array = []
 if str(spec.privacy) == "permission":
  keys = [str(spec.id)]
 var approach := "lane_north"
 if rect.get_center().y < 0.0:
  approach = "lane_south"
 _place_room(str(spec.id), str(spec.id), 1, rect, str(spec.privacy), true, "", "", approach, keys)
 return true
## 整侧带：从 lane 外沿到外墙的整片区域（宽 39，两端留 0.5）
func _pack_row(specs: Array, north: bool, row: String) -> void:
 if specs.is_empty():
  return
 var band := _row_band(north, row)
 var corridor := "lane_north" if (north and row == "A") else ("cross_north" if north else ("lane_south" if row == "A" else "cross_south"))
 var max_depth: float = band.size.y
 # 每间房的深度在本排深度内独立随机：有的贴走廊（浅），有的贴外墙（深），
 # 中间留出「退台」。这样同一排的房间深度不再雷同。
 # 关键约束：深度×宽度必须落在档位面积区间内，所以宽度反推后要校验面积，
 # 不合规就换一个深度重试（最多 24 次），仍不合规则退到整排深度。
 var depths: Array = []
 var widths: Array = []
 var total := 0.0
 for spec in specs:
  var rng_band: Array = TIER_AREA[str(spec.tier)]
  var lo: float = float(rng_band[0])
  var hi: float = float(rng_band[1])
  var target: float = rng.randf_range(lo, hi)
  var chosen_d := 0.0
  var chosen_w := 0.0
  for attempt in range(24):
   var d_frac: float = rng.randf_range(0.55, 1.0)
   var d: float = floorf(max_depth * d_frac * 2.0) / 2.0
   d = clampf(d, 3.0, max_depth)
   var w: float = maxf(3.0, target / d)
   w = floorf(w * 2.0) / 2.0
   var area := d * w
   # 面积必须在档位内（留 4% 余量，因为缩放后还会变）
   if area >= lo * 1.02 and area <= hi * 0.98:
    chosen_d = d
    chosen_w = w
    break
  if chosen_d <= 0.0:
   # 退路：用整排深度，宽度按档位中值
   chosen_d = max_depth
   chosen_w = floorf(clampf((lo + hi) * 0.5 / max_depth, 3.0, 30.0) * 2.0) / 2.0
  depths.append(chosen_d)
  widths.append(chosen_w)
  total += chosen_w
 var avail: float = band.size.x - float(specs.size()) * 0.3
 var scale: float = 1.0
 if total > avail:
  scale = avail / total
  # 缩放会等比压缩宽度，面积随之下滑。按总面积重新校准每间房的深度，
  # 保证 scale 之后面积仍在档位内。
  for i in range(specs.size()):
   var spec_i: Dictionary = specs[i]
   var rng_i: Array = TIER_AREA[str(spec_i.tier)]
   var lo_i: float = float(rng_i[0])
   var hi_i: float = float(rng_i[1])
   var w_i: float = float(widths[i]) * scale
   if w_i <= 0.01:
    continue
   var d_i: float = float(depths[i])
   # 目标面积取下限的 1.15 倍，留出安全余量
   var want: float = lo_i * 1.15
   var d_needed: float = want / w_i
   d_needed = floorf(d_needed * 2.0) / 2.0
   # 深度不能超过本排可用深度，也不能让面积超上限
   d_needed = clampf(d_needed, 3.0, max_depth)
   var area_i := d_needed * w_i
   if area_i > hi_i * 0.97:
    d_needed = floorf((hi_i * 0.95 / w_i) * 2.0) / 2.0
    d_needed = clampf(d_needed, 3.0, max_depth)
    area_i = d_needed * w_i
   # 本排深度不够、面积到不了下限：这间房改用整侧带（跨横廊），
   # 先记为待重放，由调用方放到 side band。
   if area_i < lo_i:
    _overflow_specs.append(spec_i)
    depths[i] = 0.0
    widths[i] = 0.0
    continue
   depths[i] = d_needed
 var cursor: float = band.position.x
 for i in range(specs.size()):
  var spec: Dictionary = specs[i]
  var depth: float = float(depths[i])
  if depth <= 0.01:
   continue
  var w: float = float(widths[i]) * scale
  if w < 3.2:
   w = 3.2
  w = floorf(w * 2.0) / 2.0
  if cursor + w > band.end.x + 0.01:
   w = floorf((band.end.x - cursor) * 2.0) / 2.0
  if w < 3.0:
   # 这一排已经没有横向空间了：立刻改放整侧带
   _place_in_side_band(spec)
   continue
  # 深度贴哪边：贴走廊（从走廊侧起算）或贴外墙（从外墙侧起算）
  var z: float = band.position.y
  if north == (rng.randf() < 0.5):
   z = band.end.y - depth
  var rect := Rect2(cursor, z, w, depth)
  if not contains_rect(band.grow(0.2), rect):
   rect = Rect2(cursor, band.position.y, minf(w, band.end.x - cursor), depth)
  # 放置前最后校验一次面积档位；不合规就转到整侧带
  var tier_range: Array = TIER_AREA[str(spec.tier)]
  var placed_area: float = rect.size.x * rect.size.y
  if placed_area < float(tier_range[0]) * 0.95 or placed_area > float(tier_range[1]) * 1.05:
   _place_in_side_band(spec)
   continue
  # 侧带房间（大房）可能已经压在排带上；行内放置必须避让，否则会出现 room_overlap。
  # 实测：seed 1140 的 lounge 与 movement 重叠。这里先朝走廊方向逐 0.5m 让位，让不开再转侧带。
  var guard := rect
  var cleared := false
  for attempt in range(8):
   var conflict := false
   for other in _rooms:
    if int(other.get("floor", 0)) != 1:
     continue
    if as_rect(other.rect).grow(0.05).intersects(guard):
     conflict = true
     break
   if not conflict:
    cleared = true
    break
   var dz := -0.5 if north else 0.5
   var moved := Rect2(guard.position + Vector2(0.0, dz), guard.size)
   if not contains_rect(band.grow(0.8), moved):
    break
   guard = moved
  if not cleared:
   _place_in_side_band(spec)
   continue
  rect = guard
  var keys: Array = []
  if str(spec.privacy) == "permission":
   keys = [str(spec.id)]
  var rec := _place_room(str(spec.id), str(spec.id), 1, rect, str(spec.privacy), true, "", "", corridor, keys)
  # 归属：同侧、且 x 区间包含房间中心的团
  var side_name := "north" if north else "south"
  var same_side: Array = []
  for ci in range(_clusters.size()):
   var c: Dictionary = _clusters[ci]
   if int(c.floor) != 1 or str(c.side) != side_name:
    continue
   same_side.append({"index": ci, "core": as_rect(c.core_rect)})
  same_side.sort_custom(func(a, b): return a.core.position.x < b.core.position.x)
  var owner_cluster := -1
  if not same_side.is_empty():
   var cx_room: float = rect.get_center().x
   var best_d := INF
   for entry in same_side:
    var d: float = absf(entry.core.get_center().x - cx_room)
    if d < best_d:
     best_d = d
     owner_cluster = int(entry.index)
  if owner_cluster < 0:
   for ci in range(_clusters.size()):
    if int(_clusters[ci].floor) == 1:
     owner_cluster = ci
     break
  if owner_cluster >= 0:
   _clusters[owner_cluster].room_ids.append(str(spec.id))
  cursor += w + 0.3
# ───────── 二层：外周环廊 + 四组私域单元 ─────────

func _build_floor2() -> void:
 var ring_n := Rect2(-20.0, 20.0 - RING_W, 40.0, RING_W)
 var ring_s := Rect2(-20.0, -20.0, 40.0, RING_W)
 var ring_w := Rect2(-20.0, -20.0, RING_W, 40.0)
 var ring_e := Rect2(17.0, -20.0, RING_W, 40.0)
 _add_corridor("ring_north", 2, ring_n, "ring")
 _add_corridor("ring_south", 2, ring_s, "ring")
 _add_corridor("ring_west", 2, ring_w, "ring")
 _add_corridor("ring_east", 2, ring_e, "ring")
 _new_edge("f2_ring_ne", "ring_north", "ring_east", "public_corridor", true, [], {"floor": 2, "clear_m": RING_W})
 _new_edge("f2_ring_es", "ring_east", "ring_south", "public_corridor", true, [], {"floor": 2, "clear_m": RING_W})
 _new_edge("f2_ring_sw", "ring_south", "ring_west", "public_corridor", true, [], {"floor": 2, "clear_m": RING_W})
 _new_edge("f2_ring_wn", "ring_west", "ring_north", "public_corridor", true, [], {"floor": 2, "clear_m": RING_W})

 var units := [
  {"letter": "a", "north": true, "cx": -9.0, "index": 0},
  {"letter": "b", "north": true, "cx": 9.0, "index": 1},
  {"letter": "c", "north": false, "cx": -9.0, "index": 2},
  {"letter": "d", "north": false, "cx": 9.0, "index": 3},
 ]
 for unit in units:
  var letter: String = str(unit.letter)
  var north: bool = bool(unit.north)
  var cx: float = float(unit.cx)
  var index: int = int(unit.index)
  var cid := "cluster_f2_%s" % letter
  var hall_id := "vestibule_%s" % letter
  var unit_id := "unit_%s" % letter
  var ring_node: String = "ring_north" if north else "ring_south"

  var hall_w := 10.0
  var hall_d := 5.5
  var ring_inner: float = (20.0 - RING_W) if north else (-20.0 + RING_W)
  var hall_z: float = (ring_inner - hall_d) if north else ring_inner
  var hall_rect := Rect2(cx - hall_w * 0.5, hall_z, hall_w, hall_d)

  var cluster := {"id": cid, "floor": 2, "rect": rect_array(hall_rect),
   "side": "north" if north else "south", "hall_id": hall_id, "room_ids": [],
   "spur_id": cid + "_spur"}
  _clusters.append(cluster)

  _place_room(hall_id, "threshold", 2, hall_rect, "threshold", false, "", unit_id, ring_node, [unit_id])
  cluster.room_ids.append(hall_id)

  var priv_w := 4.0
  var priv_d := 4.5
  var priv_z: float = (hall_z - priv_d) if north else (hall_z + hall_d)
  for k in range(2):
   var px: float = cx + (-2.5 if k == 0 else 2.5)
   var priv_rect := Rect2(px - priv_w * 0.5, priv_z, priv_w, priv_d)
   var pid := "private_%02d" % (index * 2 + k + 1)
   var owner := "resident_%02d" % (index * 2 + k + 1)
   _place_room(pid, "private", 2, priv_rect, "private", true, owner, unit_id, hall_id, [unit_id, owner])
   cluster.room_ids.append(pid)

# ───────── 房间与门 ─────────

func _place_room(id: String, archetype: String, floor_index: int, rect: Rect2, privacy: String,
  major: bool, owner: String, unit: String, approach: String, access: Array = []) -> Dictionary:
 var door_w: float = PRIVATE_DOOR_W if privacy == "private" else PUBLIC_DOOR_W
 var cluster_id := ""
 var best := INF
 for c in _clusters:
  if int(c.floor) != floor_index:
   continue
  var dd: float = rect_distance(rect, as_rect(c.rect))
  if dd < best:
   best = dd
   cluster_id = str(c.id)
 var label := str(TEMPLATE_LABELS.get(archetype, ""))
 if label == "":
  label = "居民私室" if privacy == "private" else ("共享前厅 / 门槛" if privacy == "threshold" else id)
 var record := {
  "id": id,
  "archetype": archetype,
  "label": label,
  "floor": floor_index,
  "rect": rect_array(rect),
  "position": position_array(rect.get_center()),
  "size": [rect.size.x, rect.size.y],
  "area_m2": snappedf(rect.size.x * rect.size.y, 0.01),
  "privacy": privacy,
  "major": major,
  "owner_id": owner,
  "unit_id": unit,
  "doors": [],
  "door_ids": [],
  "door_wall": "",
  "approach_node": approach,
  "cluster_id": cluster_id,
  "furniture_variant": rng.randi_range(0, 3),
  "clearance": {
   "door_m": door_w,
   "turn_diameter_m": 1.5,
   "capacity": 8 if privacy == "threshold" else (6 if archetype == "common_court" else 2),
  },
 }
 _rooms.append(record)
 var node_kind := "private_room" if privacy == "private" else ("threshold" if privacy == "threshold" else ("permission_room" if privacy == "permission" else "room"))
 _new_node(id, node_kind, floor_index, rect.get_center(),
  {"room": true, "room_id": id, "privacy": privacy, "major": major,
   "owner_id": owner, "unit_id": unit, "rect": rect_array(rect)})
 var keys: Array = access.duplicate()
 if privacy == "private":
  keys = [unit, owner]
 elif privacy == "threshold":
  keys = [unit]
 elif privacy == "permission":
  keys = [id]
 var wall := _choose_wall(record, approach)
 _add_door(record, approach, wall, door_w, keys, privacy == "public")
 return record

func _choose_wall(room: Dictionary, approach: String) -> String:
 var rect := as_rect(room.rect)
 var approach_rect := Rect2()
 var has_approach := false
 if _nodes.has(approach):
  var n: Dictionary = _nodes[approach]
  if n.has("rect"):
   approach_rect = as_rect(n.rect)
   has_approach = true
 if not has_approach:
  var best := INF
  for c in _corridors:
   if int(c.floor) != int(room.floor):
    continue
   var d: float = rect_distance(rect, as_rect(c.rect))
   if d < best:
    best = d
    approach_rect = as_rect(c.rect)
    has_approach = true
 if not has_approach:
  return "s"
 var best_wall := "s"
 var best_dist := INF
 for wall in ["n", "s", "w", "e"]:
  var probe := rect.get_center()
  match wall:
   "n":
    probe = Vector2(rect.get_center().x, rect.position.y)
   "s":
    probe = Vector2(rect.get_center().x, rect.end.y)
   "w":
    probe = Vector2(rect.position.x, rect.get_center().y)
   "e":
    probe = Vector2(rect.end.x, rect.get_center().y)
  var d: float = rect_distance(Rect2(probe, Vector2(0.01, 0.01)), approach_rect)
  if d < best_dist:
   best_dist = d
   best_wall = wall
 return best_wall

func _add_door(room: Dictionary, approach: String, wall: String, width: float, access: Array, is_public: bool) -> void:
 var bounds := as_rect(room.rect)
 var span: float = rng.randf_range(-0.3, 0.3)
 var center := bounds.get_center()
 if wall in ["n", "s"]:
  center.x = clampf(center.x + span, bounds.position.x + width * 0.5 + 0.3, bounds.end.x - width * 0.5 - 0.3)
  center.y = bounds.position.y if wall == "n" else bounds.end.y
 else:
  center.y = clampf(center.y + span, bounds.position.y + width * 0.5 + 0.3, bounds.end.y - width * 0.5 - 0.3)
  center.x = bounds.position.x if wall == "w" else bounds.end.x
 var wall_rect: Rect2
 var clear_rect: Rect2
 if wall in ["n", "s"]:
  wall_rect = Rect2(center.x - width * 0.5, center.y - WALL_THICKNESS_M * 0.5, width, WALL_THICKNESS_M)
  clear_rect = Rect2(center.x - width * 0.5, center.y - 0.6, width, 1.2)
 else:
  wall_rect = Rect2(center.x - WALL_THICKNESS_M * 0.5, center.y - width * 0.5, WALL_THICKNESS_M, width)
  clear_rect = Rect2(center.x - 0.6, center.y - width * 0.5, 1.2, width)
 var door_id := "door_%s" % str(room.id)
 var kind := "private_door" if str(room.privacy) == "private" else ("threshold_door" if str(room.privacy) == "threshold" else "room_door")
 var door := {
  "id": door_id, "floor": int(room.floor), "a": approach, "b": str(room.id), "room_id": str(room.id),
  "wall": wall, "offset": span, "center": position_array(center), "width": width,
  "wall_rect": rect_array(wall_rect), "rect": rect_array(clear_rect),
  "access_keys": access.duplicate(), "public": is_public, "kind": kind,
 }
 _doors.append(door)
 room.doors.append(door.duplicate(true))
 room.door_ids.append(door_id)
 room.door_wall = wall
 room.approach_node = approach
 _new_node(door_id, "door", int(room.floor), center,
  {"room": false, "room_id": str(room.id), "wall": wall, "width": width})
 if not _nodes.has(approach):
  _new_node(approach, "public_corridor", int(room.floor), center, {})
 _new_edge("approach_%s" % str(room.id), approach, str(room.id), kind, is_public, access,
  {"door_id": door_id, "width_m": width, "floor": int(room.floor)})

# ───────── 楼梯 ─────────

func _make_stairs() -> void:
 for raw in [{"id": "stairs_a", "x": -23.5}, {"id": "stairs_b", "x": 19.5}]:
  var stair: Dictionary = raw
  var id: String = str(stair.id)
  var x: float = float(stair.x)
  var footprint := Rect2(x, -4.0, 4.0, 8.0)
  var portals: Array = []
  for floor_index in [1, 2]:
   var pos := Vector2(x + 2.0, 0.0)
   var landing := Rect2(pos.x - 1.5, pos.y - 1.5, 3.0, 3.0)
   var node_id := "%s_f%d" % [id, floor_index]
   portals.append({"floor": floor_index, "position": position_array(pos), "rect": rect_array(landing), "connector_id": node_id})
   _new_node(node_id, "stair_landing", floor_index, pos, {"stairs_id": id, "portal_rect": rect_array(landing), "room": false})
   var corridor_id := "link_west" if id == "stairs_a" else "link_east"
   if floor_index == 2:
    corridor_id = "ring_west" if id == "stairs_a" else "ring_east"
   _new_edge("%s_approach_f%d" % [id, floor_index], corridor_id, node_id, "stair_approach", true, [],
    {"floor": floor_index, "landing_rect": rect_array(landing)})
  _new_edge(id + "_vertical", id + "_f1", id + "_f2", "stair", true, [], {"stairs_id": id, "width_m": 2.0})
  graph.stairs.append({"id": id, "floor": 1, "footprint": rect_array(footprint), "rect": rect_array(footprint),
   "width": 2.0, "width_m": 2.0, "public": true, "portals": portals, "connector_id": id + "_vertical"})

func _build_floor_links() -> void:
 _new_node("entrance", "entrance", 1, Vector2(-18.5, 0.0), {"outside_shell": false})
 _new_edge("entrance_spine", "entrance", "spine", "entry", true)

# ───────── 热点 / 观察 / 生成点 ─────────

## 热区必须落在可走格上。门侧 1.2m 的访问点会被家具/墙段偶尔压住，
## 实测 seed 1088 / 1283 的 hotspot_storage 就落在实心格：这里在 2m 内就近吸附。
func _snap_hotspots() -> void:
 for floor_index in [1, 2]:
  var public_grid: AStarGrid2D = build_grid(graph, floor_index, "public", [])
  for h in _hotspots:
   if int(h.get("floor", 0)) != floor_index:
    continue
   var keys: Array = h.get("access_keys", [])
   var grid: AStarGrid2D = public_grid
   if not keys.is_empty():
    grid = build_grid(graph, floor_index, "authorized", keys)
   var pos: Vector2 = as_position(h.position)
   if point_open(grid, pos):
    continue
   var found := Vector2.INF
   var radii := [0.5, 1.0, 1.5, 2.0, 2.5]
   var dirs := [Vector2(1,0), Vector2(-1,0), Vector2(0,1), Vector2(0,-1),
    Vector2(1,1).normalized(), Vector2(-1,1).normalized(),
    Vector2(1,-1).normalized(), Vector2(-1,-1).normalized()]
   for r in radii:
    for d in dirs:
     var candidate: Vector2 = pos + d * float(r)
     if point_open(grid, candidate):
      found = candidate
      break
    if found != Vector2.INF:
     break
   if found != Vector2.INF:
    h.position = position_array(found)
    for i in range(_hotspots.size()):
     if str(_hotspots[i].get("id", "")) == str(h.get("id", "")):
      _hotspots[i] = h

func _make_hotspots() -> void:
 for raw in _rooms:
  var room: Dictionary = raw
  if not bool(room.major):
   continue
  var position := _room_access_point(room)
  _hotspots.append({"id": "hotspot_%s" % str(room.id), "floor": int(room.floor), "room_id": str(room.id),
   "position": position_array(position), "capacity": int(room.clearance.capacity),
   "access_keys": required_keys(room), "privacy": str(room.privacy)})
 for area in _open_areas:
  var r := as_rect(area.rect)
  _hotspots.append({"id": "hotspot_%s" % str(area.id), "floor": int(area.floor), "room_id": "",
   "position": position_array(r.get_center()), "capacity": 4, "access_keys": [],
   "privacy": "public", "zone_id": str(area.id)})

func _room_access_point(room: Dictionary) -> Vector2:
 if room.doors.is_empty():
  return as_rect(room.rect).get_center()
 var door: Dictionary = room.doors[0]
 var center: Vector2 = as_position(door.center)
 var room_rect := as_rect(room.rect)
 match str(door.wall):
  "n":
   return Vector2(center.x, minf(center.y + 1.0, room_rect.end.y - 1.0))
  "s":
   return Vector2(center.x, maxf(center.y - 1.0, room_rect.position.y + 1.0))
  "w":
   return Vector2(minf(center.x + 1.0, room_rect.end.x - 1.0), center.y)
  "e":
   return Vector2(maxf(center.x - 1.0, room_rect.position.x + 1.0), center.y)
 return room_rect.get_center()

func _make_observer_station() -> void:
 var position := Vector2(-7.0, 0.0)
 _new_node("observer_station", "institution_site", 1, position,
  {"room": false, "station": true, "privacy": "public_sector_only", "observes": "public corridor polygons only"})
 graph.observer = {"id": "observer_station", "room_id": "", "floor": 1, "position": position_array(position),
  "capacity": 1, "access_keys": ["operator"], "privacy": "public_sector_only", "observes": "public corridor polygons only"}
 _hotspots.append({"id": "hotspot_observer", "floor": 1, "room_id": "", "position": position_array(position),
  "capacity": 1, "access_keys": ["operator"], "privacy": "public_sector_only"})

func _make_spawn_anchors() -> void:
 for i in range(RESIDENT_COUNT):
  var id := "private_%02d" % (i + 1)
  var room: Dictionary = {}
  for raw in _rooms:
   if str(raw.id) == id:
    room = raw
    break
  if room.is_empty():
   continue
  graph.spawn_anchors.append({"resident_id": "resident_%02d" % (i + 1), "room_id": id, "floor": 2,
   "position": position_array(_room_access_point(room)), "access_keys": required_keys(room)})

# ───────── 家具（避开门洞） ─────────

func _make_furniture() -> void:
 for raw in _rooms:
  var room: Dictionary = raw
  var rect := as_rect(room.rect)
  var center := rect.get_center()
  var wall: String = str(room.door_wall)
  var variant: int = int(room.furniture_variant)
  var far_sign: float = -1.0 if wall == "s" else 1.0
  if wall == "w":
   far_sign = 1.0
  elif wall == "e":
   far_sign = -1.0
  var family := str(room.archetype)
  var placements: Array = []
  if family == "common_court":
   placements.append([center + Vector2(-2.7, 1.7), Vector2(1.2, 0.55), "bench"])
   placements.append([center + Vector2(2.7, 1.7), Vector2(1.2, 0.55), "bench"])
  elif family in ["private", "threshold"]:
   if family == "private":
    placements.append([center + Vector2(0.0, far_sign * 1.2), Vector2(1.0, 0.45), "bed"])
   else:
    placements.append([center + Vector2(0.0, far_sign * 2.2), Vector2(1.6, 0.45), "bench"])
  elif family in ["reading", "interview_a", "interview_b", "archive", "display"]:
   placements.append([center + Vector2(-rect.size.x * 0.22, far_sign * 1.2), Vector2(1.0, 0.45), "desk"])
   placements.append([center + Vector2(rect.size.x * 0.22, far_sign * 1.2), Vector2(1.0, 0.45), "shelf"])
  elif family in ["dining_kitchen", "storage", "maintenance", "lounge", "maker", "movement"]:
   placements.append([center + Vector2(-rect.size.x * 0.22, far_sign * 1.2), Vector2(1.2, 0.5), "counter"])
   placements.append([center + Vector2(rect.size.x * 0.22, far_sign * 1.2), Vector2(0.5, 1.1), "storage"])
  else:
   placements.append([center + Vector2(-1.3, far_sign * 1.2), Vector2(1.0, 0.5), "table"])
   placements.append([center + Vector2(1.3, far_sign * 1.2), Vector2(0.9, 0.5), "seat"])
  for p in placements:
   _obstacle(room, p[0], p[1], p[2], variant)

func _obstacle(room: Dictionary, center: Vector2, size: Vector2, kind: String, variant: int) -> void:
 var shift := Vector2(float(variant % 2) * 0.2, float(int(variant / 2) % 2) * 0.2)
 var actual_size := Vector2(size.y, size.x) if variant == 3 else size
 var room_rect := as_rect(room.rect)
 var usable := room_rect.grow(-0.35)
 var half := actual_size * 0.5
 if usable.size.x < actual_size.x + 0.2 or usable.size.y < actual_size.y + 0.2:
  return
 var safe_center := Vector2(
  clampf(center.x + shift.x, usable.position.x + half.x, usable.end.x - half.x),
  clampf(center.y + shift.y, usable.position.y + half.y, usable.end.y - half.y))
 var rect := Rect2(safe_center - half, actual_size)
 for d in room.doors:
  var throat := as_rect(d.rect).grow(AGENT_RADIUS_M + 0.55)
  if positive_overlap(throat, rect):
   return
 _obstacles.append({"id": "furniture_%s_%02d" % [str(room.id), _count_room_obstacles(str(room.id)) + 1],
  "floor": int(room.floor), "room_id": str(room.id), "kind": kind,
  "rect": rect_array(rect), "height": 1.1, "variant": variant})

func _count_room_obstacles(room_id: String) -> int:
 var n := 0
 for o in _obstacles:
  if str(o.get("room_id", "")) == room_id:
   n += 1
 return n

func preview_alteration(base_manifest: Dictionary, event_id: String, event_index: int) -> Dictionary:
 var candidate: Dictionary = base_manifest.duplicate(true)
 var derived_seed: int = int(str(base_manifest.get("seed_text", "0"))) + event_index * 7919 + int(event_id.hash())
 var local_rng := RandomNumberGenerator.new()
 local_rng.seed = derived_seed
 var editable: Array = []
 for raw in candidate.get("rooms", []):
  if str(raw.get("privacy", "")) in ["public", "permission"]:
   editable.append(raw)
 editable.sort_custom(func(a, b): return str(a.id) < str(b.id))
 if editable.is_empty():
  return {"accepted": false, "diagnostics": ["event_has_no_editable_room"]}
 var room: Dictionary = editable[posmod(local_rng.randi(), editable.size())]
 var target_id: String = str(room.id)
 var center := as_rect(room.rect).get_center()
 var kept: Array = []
 for raw in candidate.get("obstacles", []):
  if str(raw.get("room_id", "")) != target_id:
   kept.append(raw)
 candidate.obstacles = kept
 var wall: String = str(room.get("door_wall", "s"))
 var far_sign: float = -1.0 if wall == "s" else 1.0
 var event_center := center + Vector2(-1.2, far_sign * 1.6)
 candidate.obstacles.append({"id": "event_%s_furniture" % event_id, "floor": int(room.floor), "room_id": target_id,
  "kind": "event_reconfigured", "rect": rect_array(Rect2(event_center.x - 0.3, event_center.y - 0.2, 0.6, 0.4)),
  "height": 0.8, "variant": posmod(derived_seed, 4)})
 candidate.alterations.append({"event_id": event_id, "event_index": event_index,
  "derived_seed_text": str(derived_seed), "target_room": target_id, "status": "candidate"})
 var diagnostics: Array = preload("res://room_graph_validator_v3.gd").new().validate(candidate)
 if diagnostics.is_empty():
  return {"accepted": true, "manifest": candidate, "diagnostics": []}
 return {"accepted": false, "manifest": base_manifest.duplicate(true), "diagnostics": diagnostics, "rejected_candidate": candidate}

func seed_manifest_json(input_seed: int) -> String:
 return canonical_json(generate_versioned(input_seed))

func canonical_json(manifest: Dictionary) -> String:
 return JSON.stringify(manifest, "", true, true)
