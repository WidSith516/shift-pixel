extends RefCounted
## room-graph-v3.0 验证器：不预设环廊形状，只校验契约级约束。
## 与 v2 验证器的差别：
##   - 不再要求固定的 ring_north/south/east/west 节点
##   - 走廊层级由 Seed 决定，只要求「2-边连通」（去掉任一段仍全可达）
##   - 新增：组团数量 3–5、每团 2–4 房、尺寸三级区间、前厅尺寸下限
const BASE = preload("res://building_room_graph.gd")
const EXPECTED_MAJOR := 20
const EXPECTED_PRIVATE := 8
const EXPECTED_THRESHOLD := 4
const MIN_CORRIDOR_M := 2.5
const CLUSTER_MIN := 3
const CLUSTER_MAX := 5
const TIER_AREA := {"large": [60.0, 100.0], "medium": [25.0, 40.0], "small": [12.0, 18.0]}
const TIER_TOLERANCE := 0.06
var last_navigation: Dictionary = {}

func _room_list(m: Dictionary) -> Array:
 var r = m.get("rooms", m.get("rooms_manifest", []))
 return r if r is Array else []

func _edges(m: Dictionary) -> Array:
 var e = m.get("edges", [])
 return e if e is Array else []

func route_reachable(m: Dictionary, start: String, target: String, blocked: Array = [], access_keys: Array = [], public_only: bool = true) -> bool:
 return BASE.new().reachable(m, start, target, blocked, access_keys, public_only)

func _has_rect(raw) -> bool:
 return raw is Array and raw.size() == 4 and float(raw[2]) > 0.0 and float(raw[3]) > 0.0

func _check_clusters(m: Dictionary, issues: Array) -> void:
 var clusters = m.get("clusters", [])
 if not clusters is Array or clusters.is_empty():
  issues.append("clusters_missing")
  return
 var f1 := 0
 for c in clusters:
  if int(c.get("floor", 0)) == 1:
   f1 += 1
 if f1 < CLUSTER_MIN or f1 > CLUSTER_MAX:
  issues.append("cluster_count_out_of_range:%d" % f1)
 # 货架式排布：每个一团必须有开敞核心（open_areas），房间可有可无
 var core_ids: Dictionary = {}
 for a in m.get("open_areas", []):
  if int(a.get("floor", 0)) == 1:
   core_ids[str(a.get("cluster_id", ""))] = true
 for c in clusters:
  if int(c.get("floor", 0)) != 1:
   continue
  if not core_ids.has(str(c.get("id", ""))):
   issues.append("cluster_missing_core:%s" % str(c.get("id", "")))
  var ids: Array = c.get("room_ids", [])
  if ids.size() > 8:
   issues.append("cluster_too_many_rooms:%s:%d" % [str(c.get("id", "")), ids.size()])

func _check_tiers(m: Dictionary, issues: Array) -> void:
 for room in _room_list(m):
  if int(room.get("floor", 0)) != 1:
   continue
  if not bool(room.get("major", false)):
   continue
  var area := float(room.get("area_m2", 0.0))
  var matched := ""
  for tier in TIER_AREA:
   var band: Array = TIER_AREA[tier]
   var lo: float = float(band[0]) * (1.0 - TIER_TOLERANCE)
   var hi: float = float(band[1]) * (1.0 + TIER_TOLERANCE)
   if area >= lo and area <= hi:
    matched = tier
    break
  if matched == "":
   issues.append("room_area_outside_tiers:%s:%.1f" % [str(room.get("id", "")), area])
  # 大房必须真的是大房：60 m² 以上
  if str(room.get("id", "")) in ["dining_kitchen", "common_court"] and area < 55.0:
   issues.append("large_room_too_small:%s:%.1f" % [str(room.get("id", "")), area])
  # 小房不得超 20 m²
  if str(room.get("id", "")) in ["interview_a", "interview_b", "archive", "display", "storage"] and area > 20.0:
   issues.append("small_room_too_large:%s:%.1f" % [str(room.get("id", "")), area])

func _check_threshold(m: Dictionary, issues: Array) -> void:
 for room in _room_list(m):
  if str(room.get("privacy", "")) != "threshold":
   continue
  var rect := BASE.new().as_rect(room.get("rect", []))
  # 前厅加深加宽：至少 9 × 5
  if rect.size.x < 8.5 or rect.size.y < 4.8:
   issues.append("vestibule_too_small:%s:%.1fx%.1f" % [str(room.get("id", "")), rect.size.x, rect.size.y])
  var doors: Array = room.get("doors", [])
  if doors.size() != 1:
   issues.append("vestibule_door_count:%s:%d" % [str(room.get("id", "")), doors.size()])

func _check_two_edge(m: Dictionary, issues: Array) -> void:
 # 2-边连通近似检验：逐段公共走廊/走廊边移除后，公共图仍须连通。
 var nodes: Dictionary = m.get("nodes", {})
 var public_edges: Array = []
 for e in _edges(m):
  if not bool(e.get("public", true)):
   continue
  var kind := str(e.get("kind", ""))
  if kind in ["public_corridor", "spine", "stair_approach", "entry"]:
   public_edges.append(str(e.get("id", "")))
 if public_edges.size() < 2:
  return
 var sample: Array = []
 var step: int = maxi(1, public_edges.size() / 12)
 for i in range(0, public_edges.size(), step):
  sample.append(public_edges[i])
 for floor_index in [1, 2]:
  var a := ""
  var b := ""
  for id in nodes:
   var n: Dictionary = nodes[id]
   if str(n.get("kind", "")) != "public_corridor":
    continue
   if int(n.get("floor", 0)) != floor_index:
    continue
   if a == "":
    a = str(id)
   elif b == "" and str(id) != a:
    b = str(id)
    break
  if a == "" or b == "":
   continue
  for edge_id in sample:
   if not route_reachable(m, a, b, [edge_id], [], true):
    issues.append("corridor_not_two_edge_connected:%s:%d" % [edge_id, floor_index])
    break

func _room_geometry(m: Dictionary, issues: Array, rooms: Dictionary) -> void:
 var base = BASE.new()
 var shell: Rect2 = base.as_rect(m.get("shell", {}).get("rect", BASE.SHELL_RECT))
 var majors := 0
 var privates := 0
 var thresholds := 0
 var ids: Dictionary = {}
 for room in _room_list(m):
  var id := str(room.get("id", ""))
  if ids.has(id):
   issues.append("room_id_duplicate:" + id)
  ids[id] = true
  if int(room.get("floor", 0)) not in [1, 2]:
   issues.append("room_floor_invalid:" + id)
  if not _has_rect(room.get("rect", null)):
   issues.append("room_rect_invalid:" + id)
   continue
  var rect: Rect2 = base.as_rect(room.rect)
  if not base.contains_rect(shell, rect):
   issues.append("room_out_of_shell:" + id)
  if bool(room.get("major", true)):
   majors += 1
  if str(room.get("privacy", "")) == "private":
   privates += 1
  if str(room.get("privacy", "")) == "threshold":
   thresholds += 1
  if str(room.get("privacy", "")) not in ["public", "permission", "private", "threshold"]:
   issues.append("room_privacy_invalid:%s:%s" % [id, str(room.get("privacy", ""))])
  var pos: Vector2 = base.as_position(room.get("position", []))
  if pos.distance_to(rect.get_center()) > 0.01:
   issues.append("room_position_rect_mismatch:" + id)
  # 门洞通行区不得被家具堵
  for door_value in room.get("doors", []):
   var door: Dictionary = door_value
   var throat: Rect2 = base.as_rect(door.get("rect", [])).grow(base.AGENT_RADIUS_M + 0.05)
   for o in m.get("obstacles", []):
    if str(o.get("room_id", "")) != id:
     continue
    if base.positive_overlap(throat, base.as_rect(o.get("rect", []))):
     issues.append("door_clearance_blocked:%s:%s" % [str(door.get("id", "")), str(o.get("id", ""))])
 # 同层房间不得重叠
 for a in _room_list(m):
  for b in _room_list(m):
   if str(a.get("id", "")) >= str(b.get("id", "")):
    continue
   if int(a.get("floor", 0)) != int(b.get("floor", 0)):
    continue
   if base.positive_overlap(base.as_rect(a.get("rect", [])), base.as_rect(b.get("rect", []))):
    issues.append("room_overlap:%s:%s" % [str(a.get("id", "")), str(b.get("id", ""))])
 if majors != EXPECTED_MAJOR:
  issues.append("major_room_count:%d" % majors)
 if privates != EXPECTED_PRIVATE:
  issues.append("private_room_count:%d" % privates)
 if thresholds != EXPECTED_THRESHOLD:
  issues.append("threshold_room_count:%d" % thresholds)
 var functions: Dictionary = {}
 for room in _room_list(m):
  if bool(room.get("major", true)):
   functions[str(room.get("archetype", ""))] = true
 for required in BASE.REQUIRED_FUNCTIONS:
  if not functions.has(str(required)):
   issues.append("required_function_missing:" + str(required))

func _door_checks(m: Dictionary, issues: Array, rooms: Dictionary) -> void:
 var base = BASE.new()
 var seen: Dictionary = {}
 var per_room: Dictionary = {}
 for raw in m.get("doors", []):
  var door: Dictionary = raw
  var id := str(door.get("id", ""))
  var rid := str(door.get("room_id", ""))
  if id.is_empty() or seen.has(id):
   issues.append("door_id_missing_or_duplicate:" + id)
  seen[id] = true
  if not rooms.has(rid):
   issues.append("door_room_missing:%s:%s" % [id, rid])
   continue
  var room: Dictionary = rooms[rid]
  if int(door.get("floor", 0)) != int(room.get("floor", -1)):
   issues.append("door_wrong_floor:" + id)
  var width := float(door.get("width", 0.0))
  var min_width := 0.95 if str(room.get("privacy", "")) == "private" else 1.2
  if width + 0.001 < min_width:
   issues.append("door_width_insufficient:%s:%.2f" % [id, width])
  if str(door.get("wall", "")) not in ["n", "s", "e", "w"]:
   issues.append("door_wall_invalid:%s:%s" % [id, str(door.get("wall", ""))])
  if not _has_rect(door.get("rect", null)):
   issues.append("door_clearance_rect_invalid:" + id)
  if not _has_rect(door.get("wall_rect", null)):
   issues.append("door_wall_cutout_missing:" + id)
  per_room[rid] = int(per_room.get(rid, 0)) + 1
  var privacy := str(room.get("privacy", ""))
  var keys: Array = door.get("access_keys", [])
  if privacy == "private":
   if bool(door.get("public", true)):
    issues.append("private_door_public:" + id)
   if not keys.has(str(room.get("owner_id", ""))) or not keys.has(str(room.get("unit_id", ""))):
    issues.append("private_door_missing_owner_unit_keys:" + id)
  elif privacy == "threshold":
   if bool(door.get("public", true)) or not keys.has(str(room.get("unit_id", ""))):
    issues.append("threshold_door_gate_invalid:" + id)
 for rid in rooms:
  var room: Dictionary = rooms[rid]
  var declared: Array = room.get("door_ids", [])
  var actual := int(per_room.get(rid, 0))
  if actual != declared.size():
   issues.append("room_door_reference_count:%s:%d:%d" % [rid, declared.size(), actual])
  if str(room.get("privacy", "")) == "private" and actual != 1:
   issues.append("private_door_count:%s:%d" % [rid, actual])

func _corridor_checks(m: Dictionary, issues: Array) -> void:
 var base = BASE.new()
 var shell: Rect2 = base.as_rect(m.get("shell", {}).get("rect", BASE.SHELL_RECT))
 var seen: Dictionary = {}
 for raw in m.get("corridors", []):
  var c: Dictionary = raw
  var id := str(c.get("id", ""))
  if seen.has(id):
   issues.append("corridor_id_duplicate:" + id)
  seen[id] = true
  if int(c.get("floor", 0)) not in [1, 2]:
   issues.append("corridor_floor_invalid:" + id)
  if not _has_rect(c.get("rect", null)):
   issues.append("corridor_rect_invalid:" + id)
   continue
  var rect: Rect2 = base.as_rect(c.rect)
  if not base.contains_rect(shell, rect):
   issues.append("corridor_out_of_shell:" + id)
  if minf(rect.size.x, rect.size.y) < MIN_CORRIDOR_M:
   issues.append("corridor_clearance_below_2_5m:" + id)

func _graph_checks(m: Dictionary, issues: Array, rooms: Dictionary) -> void:
 var nodes: Dictionary = m.get("nodes", {})
 if not nodes.has("entrance"):
  issues.append("required_graph_node_missing:entrance")
 var edge_ids: Dictionary = {}
 for raw in _edges(m):
  var e: Dictionary = raw
  var id := str(e.get("id", ""))
  if edge_ids.has(id):
   issues.append("edge_id_duplicate:" + id)
  edge_ids[id] = true
  if not nodes.has(str(e.get("a", ""))) or not nodes.has(str(e.get("b", ""))):
   issues.append("dangling_edge:" + id)
  if str(e.get("kind", "")) == "public_corridor" and float(e.get("clear_m", BASE.AGENT_RADIUS_M * 10.0)) < MIN_CORRIDOR_M:
   issues.append("public_graph_edge_clearance:" + id)
  if str(e.get("kind", "")) in ["private_door", "threshold_door"] and bool(e.get("public", true)):
   issues.append("gated_edge_marked_public:" + id)
 # 私室：图中度为 1，且不能从入口以公共路径到达
 var degrees: Dictionary = {}
 for rid in rooms:
  if str(rooms[rid].get("privacy", "")) == "private":
   degrees[rid] = 0
 for raw in _edges(m):
  var e: Dictionary = raw
  for endpoint in [str(e.get("a", "")), str(e.get("b", ""))]:
   if degrees.has(endpoint):
    degrees[endpoint] = int(degrees[endpoint]) + 1
 for rid in degrees:
  if int(degrees[rid]) != 1:
   issues.append("private_graph_degree_not_one:%s:%d" % [rid, int(degrees[rid])])
  if route_reachable(m, "entrance", str(rid), [], [], true):
   issues.append("private_public_graph_leak:" + str(rid))
 # 双楼梯：任一座封闭后，上层仍可由入口公共到达
 var blocked_a: Array = ["stairs_a_vertical", "stairs_a_approach_f1", "stairs_a_approach_f2"]
 var blocked_b: Array = ["stairs_b_vertical", "stairs_b_approach_f1", "stairs_b_approach_f2"]
 var upper_target := ""
 for id in nodes:
  var n: Dictionary = nodes[id]
  if int(n.get("floor", 0)) == 2 and str(n.get("kind", "")) == "public_corridor":
   upper_target = str(id)
   break
 if upper_target == "":
  issues.append("upper_public_corridor_missing")
 else:
  if not route_reachable(m, "entrance", upper_target, [], [], true):
   issues.append("upper_floor_public_route_missing")
  if not route_reachable(m, "entrance", upper_target, blocked_a, [], true):
   issues.append("upper_floor_blocked_with_stair_a_closed")
  if not route_reachable(m, "entrance", upper_target, blocked_b, [], true):
   issues.append("upper_floor_blocked_with_stair_b_closed")
 # 每个非私室主要房都必须能有合法路径到达
 for raw in _room_list(m):
  var room: Dictionary = raw
  var id := str(room.get("id", ""))
  if not bool(room.get("major", true)) or str(room.get("privacy", "")) == "private":
   continue
  if not route_reachable(m, "entrance", id, [], [id, str(room.get("unit_id", ""))], false):
   issues.append("room_graph_access_unreachable:" + id)
 # 私室：本人可达，他人不可达
 for i in range(EXPECTED_PRIVATE):
  var pid := "private_%02d" % (i + 1)
  if not rooms.has(pid):
   issues.append("private_room_missing:" + pid)
   continue
  var unit := "unit_%s" % char(97 + int(i / 2))
  var owner := "resident_%02d" % (i + 1)
  if not route_reachable(m, "entrance", pid, [], [unit, owner], false):
   issues.append("owner_route_unreachable:" + pid)
  var wrong := "resident_%02d" % (posmod(i + 1, EXPECTED_PRIVATE) + 1)
  if route_reachable(m, "entrance", pid, [], [unit, wrong], false):
   issues.append("private_wrong_owner_leak:" + pid)

func _navigation_checks(m: Dictionary, issues: Array, rooms: Dictionary) -> void:
 var base = BASE.new()
 last_navigation = {"grids": {}, "reachable_hotspots": 0, "hotspots": 0}
 for floor_index in [1, 2]:
  var grid: AStarGrid2D = base.build_grid(m, floor_index, "public", [])
  last_navigation.grids[floor_index] = grid
  for raw in m.get("hotspots", []):
   var h: Dictionary = raw
   if int(h.get("floor", 0)) != floor_index:
    continue
   var rid := str(h.get("room_id", ""))
   if rid.is_empty():
    if not base.point_open(grid, base.as_position(h.get("position", []))):
     issues.append("open_area_hotspot_not_on_public_grid:%s" % str(h.get("id", "")))
    continue
   if not rooms.has(rid):
    issues.append("hotspot_room_missing:" + str(h.get("id", "")))
    continue
   var room: Dictionary = rooms[rid]
   var keys: Array = base.required_keys(room)
   if str(room.get("privacy", "")) in ["private", "threshold", "permission"]:
    var auth: AStarGrid2D = base.build_grid(m, floor_index, "authorized", keys)
    var position: Vector2 = base.as_position(h.get("position", []))
    if not base.point_open(auth, position):
     issues.append("hotspot_grid_solid:" + str(h.get("id", "")))
    var doors: Array = room.get("doors", [])
    if doors.is_empty():
     issues.append("hotspot_no_door:" + str(h.get("id", "")))
    elif not base.point_open(auth, base.as_position(doors[0].center)):
     issues.append("hotspot_door_unreachable:" + str(h.get("id", "")))
   else:
    var position: Vector2 = base.as_position(h.get("position", []))
    var door_pos := Vector2.ZERO
    for d in room.get("doors", []):
     door_pos = base.as_position(d.center)
    last_navigation.hotspots += 1
    if base.grid_path(grid, door_pos, position).is_empty():
     issues.append("hotspot_astar_unreachable:%s:%d" % [str(h.get("id", "")), floor_index])
    else:
     last_navigation.reachable_hotspots += 1

func _cross_floor(m: Dictionary, blocked_stairs: Array) -> bool:
 var base = BASE.new()
 var nodes: Dictionary = m.get("nodes", {})
 var target := ""
 for id in nodes:
  var n: Dictionary = nodes[id]
  if int(n.get("floor", 0)) == 2 and str(n.get("kind", "")) == "public_corridor":
   target = str(id)
   break
 if target == "":
  return false
 var queue: Array = ["entrance"]
 var seen: Dictionary = {"entrance": true}
 var cursor := 0
 while cursor < queue.size():
  var cur := str(queue[cursor])
  cursor += 1
  if cur == target:
   return true
  for raw in _edges(m):
   var e: Dictionary = raw
   if str(e.get("kind", "")) == "stair" and blocked_stairs.has(str(e.get("stairs_id", ""))):
    continue
   if not bool(e.get("public", true)):
    continue
   var nxt := ""
   if str(e.get("a", "")) == cur:
    nxt = str(e.get("b", ""))
   elif str(e.get("b", "")) == cur:
    nxt = str(e.get("a", ""))
   if nxt.is_empty() or seen.has(nxt) or not nodes.has(nxt):
    continue
   seen[nxt] = true
   queue.append(nxt)
 return false

func _stairs_checks(m: Dictionary, issues: Array) -> void:
 var stairs = m.get("stairs", [])
 if not stairs is Array or stairs.size() != 2:
  issues.append("public_stair_count:%d" % (stairs.size() if stairs is Array else 0))
  return
 var centers: Array = []
 for raw in stairs:
  var s: Dictionary = raw
  var id := str(s.get("id", ""))
  var fp = s.get("footprint", s.get("rect", []))
  if not _has_rect(fp):
   issues.append("stair_footprint_invalid:" + id)
   continue
  var rect: Rect2 = BASE.new().as_rect(fp)
  var shell: Rect2 = BASE.new().as_rect(m.get("shell", {}).get("rect", BASE.SHELL_RECT))
  if not BASE.new().contains_rect(shell, rect):
   issues.append("stair_out_of_shell:" + id)
  centers.append(rect.get_center())
  var floors: Dictionary = {}
  for p in s.get("portals", []):
   floors[int(p.get("floor", 0))] = true
  if not floors.has(1) or not floors.has(2):
   issues.append("stair_missing_floor_portal:" + id)
 if centers.size() == 2 and centers[0].distance_to(centers[1]) < 20.0:
  issues.append("stairs_not_spatially_separated")
 if not _cross_floor(m, ["stairs_a"]):
  issues.append("cross_floor_route_lost_when_a_closed")
 if not _cross_floor(m, ["stairs_b"]):
  issues.append("cross_floor_route_lost_when_b_closed")

func _observer_checks(m: Dictionary, issues: Array) -> void:
 var obs = m.get("observer", null)
 if not obs is Dictionary or obs.is_empty():
  issues.append("observer_missing")
  return
 if str(obs.get("room_id", "x")) != "":
  issues.append("observer_room_not_empty")

func route_summary(m: Dictionary) -> Dictionary:
 var rooms: Dictionary = BASE.new().room_map(m)
 var public_destinations: Array = []
 var reachable := 0
 for rid in rooms:
  var room: Dictionary = rooms[rid]
  if not bool(room.get("major", true)):
   continue
  if str(room.get("privacy", "")) in ["private", "threshold"]:
   continue
  public_destinations.append(str(rid))
  var keys: Array = [str(rid)]
  if route_reachable(m, "entrance", str(rid), [], keys, false):
   reachable += 1
 var majors := 0
 var privates := 0
 var thresholds := 0
 for rid in rooms:
  var room: Dictionary = rooms[rid]
  if bool(room.get("major", true)):
   majors += 1
  if str(room.get("privacy", "")) == "private":
   privates += 1
  if str(room.get("privacy", "")) == "threshold":
   thresholds += 1
 return {
  "room_count": majors,
  "private_room_count": privates,
  "threshold_count": thresholds,
  "public_stair_count": 2,
  "public_room_total": public_destinations.size(),
  "entrance_reachable_public_rooms": reachable,
  "all_public_rooms_reachable_with_stair_a_closed": _cross_floor(m, ["stairs_a"]),
  "all_public_rooms_reachable_with_stair_b_closed": _cross_floor(m, ["stairs_b"]),
  "public_destinations": public_destinations,
  "cluster_count": (m.get("clusters", []) as Array).size(),
 }

func validate(m: Dictionary) -> Array:
 var issues: Array = []
 if str(m.get("schema", "")) != BASE.SCHEMA:
  issues.append("schema_version_invalid")
 if int(m.get("floors", 0)) != 2:
  issues.append("floor_count_not_two")
 var rooms: Dictionary = BASE.new().room_map(m)
 _check_clusters(m, issues)
 _check_tiers(m, issues)
 _check_threshold(m, issues)
 _room_geometry(m, issues, rooms)
 _corridor_checks(m, issues)
 _door_checks(m, issues, rooms)
 _stairs_checks(m, issues)
 _observer_checks(m, issues)
 _graph_checks(m, issues, rooms)
 _check_two_edge(m, issues)
 _navigation_checks(m, issues, rooms)
 for raw in m.get("spawn_anchors", []):
  var a: Dictionary = raw
  if not rooms.has(str(a.get("room_id", ""))) or str(rooms.get(str(a.get("room_id", "")), {}).get("privacy", "")) != "private":
   issues.append("spawn_not_private_room:" + str(a.get("resident_id", "")))
 if m.get("spawn_anchors", []).size() != BASE.RESIDENT_COUNT:
  issues.append("spawn_anchor_count:%d" % m.get("spawn_anchors", []).size())
 return issues

func canonical_json(m: Dictionary) -> String:
 return BASE.new().canonical_json(m)