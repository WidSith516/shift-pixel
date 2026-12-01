extends RefCounted
# Shared metric floor plan used by pathfinding, scene construction and tests.
const CELL = 0.25
const ORIGIN = Vector2(-9.5,-6.0)
const GRID_SIZE = Vector2i(77,51)
const CENTERS = [Vector2(-5.5,-3.1),Vector2(0,-3.1),Vector2(5.5,-3.1),Vector2(-5.5,3.1),Vector2(0,3.1),Vector2(5.5,3.1)]
const ZONE_NAMES = ["居住室","配给室","维护室","档案室","限期隔离","公共议事室"]
const STATIONS = {
 "rest":{"zone":0,"offset":Vector2(-0.25,0.55),"name":"床位与休息通道","capacity":2},
 "ration":{"zone":1,"offset":Vector2(0,-0.75),"name":"配给工作台","capacity":2},
 "water":{"zone":2,"offset":Vector2(1.8,-0.65),"name":"净水设备","capacity":1},
 "maintenance":{"zone":2,"offset":Vector2(-0.3,0.4),"name":"设备维护面板","capacity":1},
 "archive":{"zone":3,"offset":Vector2(0,-0.95),"name":"原件核查桌","capacity":1},
 "care":{"zone":0,"offset":Vector2(-0.3,1.45),"name":"照料与替班区","capacity":2},
 "liaison":{"zone":5,"offset":Vector2(1.5,-1.9),"name":"通讯终端","capacity":1},
 "social":{"zone":5,"offset":Vector2(0,1.35),"name":"议事桌与公共留言","capacity":3},
 "appeal":{"zone":3,"offset":Vector2(-1.9,-0.9),"name":"异议投递点","capacity":2},
 "isolation":{"zone":4,"offset":Vector2(-1.1,-0.45),"name":"隔离复核点","capacity":1}
}
var grid: AStarGrid2D
var obstacles: Array[Rect2] = []

func _init() -> void:
 _make_obstacles()
 grid=AStarGrid2D.new()
 grid.region=Rect2i(Vector2i.ZERO,GRID_SIZE)
 grid.cell_size=Vector2.ONE*CELL
 grid.offset=ORIGIN
 grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
 grid.default_compute_heuristic=AStarGrid2D.HEURISTIC_OCTILE
 grid.default_estimate_heuristic=AStarGrid2D.HEURISTIC_OCTILE
 grid.update()
 for x in range(GRID_SIZE.x):
  for y in range(GRID_SIZE.y):
   var id=Vector2i(x,y)
   grid.set_point_solid(id,not walkable(grid.get_point_position(id)))

func _make_obstacles() -> void:
 _ob(0,Vector2(-1.3,0),Vector2(1.3,2.2))
 _ob(0,Vector2(0.8,0),Vector2(1.3,2.2))
 _ob(0,Vector2(1.6,-1.5),Vector2(0.65,0.52))
 _ob(1,Vector2(0,-0.8),Vector2(3.7,1.0))
 _ob(1,Vector2(1.6,1),Vector2(1.0,0.7))
 _ob(1,Vector2(-1.3,1.1),Vector2(1.2,0.7))
 for x in [-1.25,0.65]: _ob(2,Vector2(x,-0.7),Vector2(1.2,1.1))
 _ob(2,Vector2(0,1.25),Vector2(2.7,0.65))
 _ob(3,Vector2(0,1.65),Vector2(3.9,0.65))
 _ob(3,Vector2(0,0.15),Vector2(2.8,1.2))
 _ob(4,Vector2(-1.1,-0.45),Vector2(1.2,2.2))
 _ob(4,Vector2(0.45,-0.78),Vector2(0.1,1.28))
 _ob(4,Vector2(0.45,0.68),Vector2(0.1,1.52))
 _ob(5,Vector2(0,1.35),Vector2(2.9,1.2))
 for x in [-0.9,0.9]: _ob(5,Vector2(x,2.0),Vector2(0.65,0.5))

func _ob(zone: int,c: Vector2,size: Vector2) -> void:
 obstacles.append(Rect2(CENTERS[zone]+c-size*0.5,size).grow(0.14))

func walkable(p: Vector2) -> bool:
 var floor_ok=Rect2(-9.0,-0.62,18.0,1.24).has_point(p)
 for c in CENTERS:
  if Rect2(c-Vector2(2.18,2.04),Vector2(4.36,4.08)).has_point(p): floor_ok=true
  # Each interior has an actual opening facing the common circulation spine.
  var near_z=-1.45 if c.y<0 else 0.0
  if Rect2(c.x-0.65,near_z,1.3,1.45).has_point(p): floor_ok=true
 if not floor_ok:return false
 for r in obstacles:
  if r.has_point(p):return false
 return true

func cell(p: Vector2) -> Vector2i:
 var v=(p-ORIGIN)/CELL
 return Vector2i(clampi(roundi(v.x),0,GRID_SIZE.x-1),clampi(roundi(v.y),0,GRID_SIZE.y-1))

func nearest(p: Vector2) -> Vector2:
 var id=cell(p)
 if not grid.is_point_solid(id): return grid.get_point_position(id)
 for radius in range(1,20):
  for x in range(-radius,radius+1):
   for y in range(-radius,radius+1):
    var q=id+Vector2i(x,y)
    if grid.is_in_boundsv(q) and not grid.is_point_solid(q): return grid.get_point_position(q)
 return Vector2(0,0)

func path(from: Vector2,to: Vector2) -> PackedVector2Array:
 return grid.get_point_path(cell(nearest(from)),cell(nearest(to)))

func station(key: String) -> Vector2:
 var s: Dictionary=STATIONS.get(key,STATIONS.social)
 return nearest(CENTERS[int(s.zone)]+s.offset)

func start_position(index: int) -> Vector2:
 var homes=[Vector2(-7.0,-3.5),Vector2(7.0,-3.6),Vector2(0.0,0.0),Vector2(-7.5,4.0),Vector2(0.0,5.0),Vector2(7.0,4.5)]
 return nearest(homes[index%homes.size()])

func zone_at(p: Vector2) -> int:
 for i in range(CENTERS.size()):
  if Rect2(CENTERS[i]-Vector2(2.45,2.4),Vector2(4.9,4.8)).has_point(p):return i
 return -1

func safe_points(zone: int) -> Array:
 var result=[]
 for dx in [-1.75,-0.25,1.75]:
  for dy in [-1.6,0.1,1.7]:
   var p=nearest(CENTERS[zone]+Vector2(dx,dy))
   if zone_at(p)==zone:result.append(p)
 return result
