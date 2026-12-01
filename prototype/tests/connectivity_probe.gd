extends SceneTree
const H=preload("res://habitat_layout.gd")
func _initialize():
 var h=H.new()
 var visited={}
 var cc=0
 for x in range(h.GRID_SIZE.x):
  for y in range(h.GRID_SIZE.y):
   var p=Vector2i(x,y)
   if h.grid.is_point_solid(p) or visited.has(p):continue
   cc+=1
   var q=[p]; visited[p]=cc
   while not q.is_empty():
    var a=q.pop_front()
    for d in [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]:
     var b=a+d
     if h.grid.is_in_boundsv(b) and not h.grid.is_point_solid(b) and not visited.has(b):
      visited[b]=cc;q.append(b)
 print("components",cc)
 var starts=[]
 for i in range(6):
  var id=h.cell(h.start_position(i));starts.append(visited.get(id,-1));print("start",i,h.start_position(i),"cell",id,"component",visited.get(id,-1))
 for key in h.STATIONS:
  var id=h.cell(h.station(key));print("station",key,h.station(key),"comp",visited.get(id,-1))
 quit()
