extends RefCounted
## Shared geometry/navigation contract; intentionally independent of v0.3.
## Rect arrays are [min_x,min_z,width,depth], positions are [x,z], floors are 1/2.
const SCHEMA := "SHIFT-room-graph-v2"
const FLOOR_HEIGHT_M := 3.6
const CELL_M := 0.5
const AGENT_RADIUS_M := 0.25
const WALL_THICKNESS_M := 0.2
const SHELL_RECT := [-24.0,-20.0,48.0,40.0]
const ROOM_COUNT := 20
const RESIDENT_COUNT := 8
const REQUIRED_FUNCTIONS := ["common_court","dining_kitchen","lounge","reading","maker","movement","interview_a","interview_b","archive","display","maintenance","storage"]
const TEMPLATE_LABELS := {
 "common_court":"公共中庭 / 活动厅", "dining_kitchen":"共同用餐 / 生活厨房", "lounge":"小组客厅 / 退让区",
 "reading":"阅读 / 安静停留", "maker":"共同制作", "movement":"轻活动室", "interview_a":"预约访谈 A",
 "interview_b":"预约访谈 B", "archive":"受限原始档案", "display":"授权公开展示", "maintenance":"维护 / 能源设备", "storage":"储藏 / 洗衣"
}

func as_rect(raw: Array) -> Rect2:
 if raw.size()!=4:return Rect2()
 return Rect2(float(raw[0]),float(raw[1]),float(raw[2]),float(raw[3]))

func rect_array(value: Rect2) -> Array:
 return [value.position.x,value.position.y,value.size.x,value.size.y]

func as_position(raw: Array) -> Vector2:
 if raw.size()!=2:return Vector2.ZERO
 return Vector2(float(raw[0]),float(raw[1]))

func position_array(value: Vector2) -> Array:
 return [value.x,value.y]

func contains_rect(outer: Rect2, inner: Rect2, epsilon: float=0.001) -> bool:
 return inner.size.x>0.0 and inner.size.y>0.0 and inner.position.x>=outer.position.x-epsilon and inner.position.y>=outer.position.y-epsilon and inner.end.x<=outer.end.x+epsilon and inner.end.y<=outer.end.y+epsilon

func positive_overlap(a: Rect2,b: Rect2) -> bool:
 return minf(a.end.x,b.end.x)-maxf(a.position.x,b.position.x)>0.001 and minf(a.end.y,b.end.y)-maxf(a.position.y,b.position.y)>0.001

func rect_distance(a: Rect2,b: Rect2) -> float:
 var dx: float=maxf(0.0,maxf(a.position.x-b.end.x,b.position.x-a.end.x))
 var dz: float=maxf(0.0,maxf(a.position.y-b.end.y,b.position.y-a.end.y))
 return Vector2(dx,dz).length()

func room_map(manifest: Dictionary) -> Dictionary:
 var result: Dictionary={}
 for raw in manifest.get("rooms",manifest.get("rooms_manifest",[])):
  if raw is Dictionary:result[str(raw.get("id",""))]=raw
 return result

func wall_code(raw: String) -> String:
 match raw:
  "north": return "n"
  "south": return "s"
  "west": return "w"
  "east": return "e"
 return raw

func required_keys(room: Dictionary) -> Array:
 var privacy: String=str(room.get("privacy","public"))
 if privacy=="private":return [str(room.get("unit_id","")),str(room.get("owner_id",""))]
 if privacy=="threshold":return [str(room.get("unit_id",""))]
 if privacy in ["permission","restricted"]:return [str(room.get("id",""))]
 return []

func keys_allow(required: Array,provided: Array) -> bool:
 if provided.has("*"):return true
 for key in required:
  if str(key).is_empty() or not provided.has(str(key)):return false
 return true

func _paint(grid: AStarGrid2D,area: Rect2,solid: bool) -> void:
 if area.size.x<=0.0 or area.size.y<=0.0:return
 var first: Vector2i=Vector2i(ceili((area.position.x-grid.offset.x)/CELL_M),ceili((area.position.y-grid.offset.y)/CELL_M))
 var last: Vector2i=Vector2i(ceili((area.end.x-grid.offset.x)/CELL_M),ceili((area.end.y-grid.offset.y)/CELL_M))
 var clipped: Rect2i=Rect2i(first,last-first).intersection(grid.region)
 if clipped.size.x>0 and clipped.size.y>0:grid.fill_solid_region(clipped,solid)

func build_grid(manifest: Dictionary,floor_index: int,mode: String="public",access_keys: Array=[],blocked_stairs: Array=[]) -> AStarGrid2D:
 var shell_data: Dictionary=manifest.get("shell",{})
 var shell: Rect2=as_rect(shell_data.get("rect",SHELL_RECT))
 var grid: AStarGrid2D=AStarGrid2D.new()
 grid.region=Rect2i(Vector2i.ZERO,Vector2i(ceili(shell.size.x/CELL_M),ceili(shell.size.y/CELL_M)))
 grid.cell_size=Vector2.ONE*CELL_M
 grid.offset=shell.position+Vector2.ONE*(CELL_M*0.5)
 grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER
 grid.default_compute_heuristic=AStarGrid2D.HEURISTIC_MANHATTAN
 grid.default_estimate_heuristic=AStarGrid2D.HEURISTIC_MANHATTAN
 grid.update()
 grid.fill_solid_region(grid.region,true)
 for raw in manifest.get("corridors",[]):
  var corridor: Dictionary=raw
  if int(corridor.get("floor",0))==floor_index:_paint(grid,as_rect(corridor.get("rect",[])).grow(-AGENT_RADIUS_M),false)
 for raw in manifest.get("stairs",[]):
  var stair: Dictionary=raw
  if blocked_stairs.has(str(stair.get("id",""))):
   for portal_raw in stair.get("portals",[]):
    var blocked_portal: Dictionary=portal_raw
    if int(blocked_portal.get("floor",0))==floor_index:_paint(grid,as_rect(blocked_portal.get("rect",[])),true)
   continue
  for portal_raw in stair.get("portals",[]):
   var portal: Dictionary=portal_raw
   if int(portal.get("floor",0))==floor_index:_paint(grid,as_rect(portal.get("rect",[])).grow(-AGENT_RADIUS_M),false)
 var rooms: Dictionary=room_map(manifest)
 var allowed: Dictionary={}
 for room_id in rooms:
  var room: Dictionary=rooms[room_id]
  if int(room.get("floor",0))!=floor_index:continue
  var privacy: String=str(room.get("privacy",""))
  var room_allowed: bool=false
  if mode=="all":room_allowed=true
  elif mode=="public":room_allowed=privacy=="public"
  elif mode=="authorized":room_allowed=keys_allow(required_keys(room),access_keys)
  if room_allowed:
   allowed[str(room_id)]=true
   _paint(grid,as_rect(room.get("rect",[])).grow(-AGENT_RADIUS_M),false)
 for raw in manifest.get("doors",[]):
  var door: Dictionary=raw
  if int(door.get("floor",0))!=floor_index:continue
  var room_id: String=str(door.get("room_id",""))
  if not allowed.has(room_id):continue
  if not keys_allow(door.get("access_keys",[]),access_keys) and mode!="public":continue
  var approach: String=str(door.get("a",""))
  if rooms.has(approach) and not allowed.has(approach):continue
  _paint(grid,as_rect(door.get("rect",[])).grow(-AGENT_RADIUS_M),false)
 for raw in manifest.get("obstacles",[]):
  var obstacle: Dictionary=raw
  # 显式矮件（床/凳/垫/桌 ≤0.55m）可跨越：不堵寻路（与 pcg_habitat 同一语义）
  if obstacle.has("h_m") and float(obstacle.get("h_m", 0.8)) <= 0.55:continue
  if int(obstacle.get("floor",0))==floor_index:_paint(grid,as_rect(obstacle.get("rect",[])).grow(AGENT_RADIUS_M),true)
 return grid

func grid_cell(grid: AStarGrid2D,position: Vector2) -> Vector2i:
 return Vector2i(roundi((position.x-grid.offset.x)/CELL_M),roundi((position.y-grid.offset.y)/CELL_M))

func point_open(grid: AStarGrid2D,position: Vector2) -> bool:
 var cell: Vector2i=grid_cell(grid,position)
 return grid.is_in_boundsv(cell) and not grid.is_point_solid(cell)

func grid_path(grid: AStarGrid2D,from: Vector2,to: Vector2) -> PackedVector2Array:
 var start: Vector2i=grid_cell(grid,from);var end: Vector2i=grid_cell(grid,to)
 if not grid.is_in_boundsv(start) or not grid.is_in_boundsv(end):return PackedVector2Array()
 if grid.is_point_solid(start) or grid.is_point_solid(end):return PackedVector2Array()
 return grid.get_point_path(start,end)

func reachable(manifest: Dictionary,start: String,target: String,blocked: Array=[],access_keys: Array=[],public_only: bool=true) -> bool:
 var nodes: Dictionary=manifest.get("nodes",{})
 if not nodes.has(start) or not nodes.has(target):return false
 var queue: Array=[start];var seen: Dictionary={start:true};var cursor: int=0
 while cursor<queue.size():
  var current: String=str(queue[cursor]);cursor+=1
  if current==target:return true
  for raw in manifest.get("edges",[]):
   var edge: Dictionary=raw
   if blocked.has(str(edge.get("id",""))):continue
   if public_only and not bool(edge.get("public",true)):continue
   if not keys_allow(edge.get("access_keys",[]),access_keys):continue
   var next: String=""
   if str(edge.get("a",""))==current:next=str(edge.get("b",""))
   elif str(edge.get("b",""))==current:next=str(edge.get("a",""))
   if next.is_empty() or seen.has(next):continue
   seen[next]=true;queue.append(next)
 return false

func canonical_json(manifest: Dictionary) -> String:
 return JSON.stringify(manifest,"",true,true)
