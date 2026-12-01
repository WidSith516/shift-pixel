import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\room_graph_generator.gd")
s = p.read_text(encoding="utf-8")

# ---------------------------------------------------------------- 1. 行内放置避让
old = '''  var keys: Array = []
  if str(spec.privacy) == "permission":
   keys = [str(spec.id)]
  var rec := _place_room(str(spec.id), str(spec.id), 1, rect, str(spec.privacy), true, "", "", corridor, keys)'''
new = '''  # 侧带房间（大房）可能已经压在排带上；行内放置必须避让，否则会出现 room_overlap。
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
  var rec := _place_room(str(spec.id), str(spec.id), 1, rect, str(spec.privacy), true, "", "", corridor, keys)'''
assert old in s
s = s.replace(old, new, 1)

# ---------------------------------------------------------------- 2. 热区吸附到可走格
old2 = ''' graph.stations = graph.hotspots.duplicate(true)'''
new2 = ''' _snap_hotspots()
 graph.hotspots = _hotspots.duplicate(true)
 graph.stations = graph.hotspots.duplicate(true)'''
assert old2 in s
s = s.replace(old2, new2, 1)

# 追加实现（放在 _make_hotspots 之前）
anchor = '''func _make_hotspots() -> void:'''
impl = '''## 热区必须落在可走格上。门侧 1.2m 的访问点会被家具/墙段偶尔压住，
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

func _make_hotspots() -> void:'''
assert anchor in s
s = s.replace(anchor, impl, 1)

p.write_text(s, encoding="utf-8")
print("patched generator", len(s))
