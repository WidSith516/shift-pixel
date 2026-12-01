from pathlib import Path
p=Path(r'D:\shift-pixel\prototype\graybox_3d_view.gd')
s=p.read_text(encoding='utf-8')
# Replace floor plate, room/wall/access and corridor/stair/hotspot rendering funcs for v2 primitive schema.
def replace_func(s,name,next_name,new):
 a=s.index('func '+name)
 b=s.index('\nfunc '+next_name,a)
 return s[:a]+new.rstrip()+'\n'+s[b:]
s=replace_func(s,'_draw_floor_plate(floor:int,shell:Dictionary) -> void:','_draw_room(room:Dictionary) -> void:', '''func _draw_floor_plate(floor:int,shell:Dictionary) -> void:
 var rect:Array=shell.get("rect",[-24.0,-20.0,48.0,40.0])
 if rect.size()!=4:return
 var x=float(rect[0]);var z=float(rect[1]);var w=float(rect[2]);var d=float(rect[3])
 var y=float(floor-1)*float(manifest.get("shell",{}).get("floor_height_m",3.6))-.18
 _box(Vector3(x+w*.5,y,z+d*.5),Vector3(w,.22,d),"floor")
 _box(Vector3(x+w*.5,y-.13,z+d*.5),Vector3(w+.4,.08,d+.4),"trim")''')
s=replace_func(s,'_draw_room(room:Dictionary) -> void:','_walls(room:Dictionary,c:Vector2,y:float,w:float,d:float,key:String) -> void:', '''func _draw_room(room:Dictionary) -> void:
 var rect:Array=room.get("rect",[])
 if rect.size()!=4:return
 var floor=int(room.get("floor",1));var y=float(floor-1)*float(manifest.get("shell",{}).get("floor_height_m",3.6))
 var x=float(rect[0]);var z=float(rect[1]);var width=float(rect[2]);var depth=float(rect[3])
 var privacy=str(room.get("privacy","public"));var key="private" if privacy=="private" else ("threshold" if privacy=="threshold" else ("restricted" if privacy in ["restricted","permission"] else "public"))
 var label=Label3D.new();label.text=str(room.get("label",room.get("id","room")));label.font_size=23;label.pixel_size=.0065;label.position=Vector3(x+width*.5,y+2.65,z+depth*.5);label.billboard=BaseMaterial3D.BILLBOARD_ENABLED;label.modulate=palette[key].albedo_color.lightened(.23);label.outline_size=5;label.outline_modulate=Color("101820");model.add_child(label);labels.append(label)
 _box(Vector3(x+width*.5,y+.015,z+depth*.5),Vector3(width,.06,depth),key)
 _walls_v2(room,Vector2(x,z),y,width,depth,key)
 if show_privacy and privacy in ["private","threshold","permission","restricted"]:
  for door in room.get("doors",[]):_door_badge_v2(door,y)

func _door_offset(door:Dictionary,wall:String,origin:Vector2,width:float,depth:float) -> float:
 var center:Array=door.get("center",[])
 if center.size()==2:
  return float(center[0])-origin.x if wall in ["n","s"] else float(center[1])-origin.y
 return float(door.get("offset",0.0))

func _walls_v2(room:Dictionary,origin:Vector2,y:float,w:float,d:float,key:String) -> void:
 var h=2.65;var t=.16;var doors:Array=room.get("doors",[])
 _wall_side_v2(doors,"n",Vector3(origin.x+w*.5,y+h*.5,origin.y),w,h,t,true,key,origin,w,d)
 _wall_side_v2(doors,"s",Vector3(origin.x+w*.5,y+h*.5,origin.y+d),w,h,t,true,key,origin,w,d)
 _wall_side_v2(doors,"w",Vector3(origin.x,y+h*.5,origin.y+d*.5),d,h,t,false,key,origin,w,d)
 _wall_side_v2(doors,"e",Vector3(origin.x+w,y+h*.5,origin.y+d*.5),d,h,t,false,key,origin,w,d)

func _wall_side_v2(doors:Array,side:String,center:Vector3,length:float,height:float,thick:float,horizontal:bool,key:String,origin:Vector2,room_w:float,room_d:float) -> void:
 var intervals:Array=[]
 for door in doors:
  if not door is Dictionary or str(door.get("wall",""))!=side:continue
  var width=float(door.get("width",1.0));var offset=_door_offset(door,side,origin,room_w,room_d)
  intervals.append(Vector2(offset-width*.5,offset+width*.5))
 intervals.sort_custom(func(a,b):return a.x<b.x)
 var cursor=-length*.5
 for interval in intervals:
  var left=clampf(float(interval.x),-length*.5,length*.5);var right=clampf(float(interval.y),-length*.5,length*.5)
  if left>cursor:_wall_piece(center,Vector3(1,0,0) if horizontal else Vector3(0,0,1),cursor,left,height,thick,key)
  if right>left:
   var axis=Vector3(1,0,0) if horizontal else Vector3(0,0,1)
   var pos=center+axis*((left+right)*.5)+Vector3(0,-height*.26,0)
   _box(pos,Vector3((right-left)+thick,height*.48,thick) if horizontal else Vector3(thick,height*.48,(right-left)+thick),"door")
  cursor=maxf(cursor,right)
 if cursor<length*.5:_wall_piece(center,Vector3(1,0,0) if horizontal else Vector3(0,0,1),cursor,length*.5,height,thick,key)

func _door_badge_v2(door:Dictionary,y:float) -> void:
 var rect:Array=door.get("rect",[])
 if rect.size()!=4:return
 var center:Array=door.get("center",[])
 if center.size()!=2:return
 var x=float(center[0]);var z=float(center[1]);var width=float(door.get("width",1.0));var wall=str(door.get("wall","n"))
 var color_key="observer" if bool(door.get("consent_required",false)) or not bool(door.get("public",false)) else "door"
 var dimensions=Vector3(width,.12,.32) if wall in ["n","s"] else Vector3(.32,.12,width)
 _box(Vector3(x,y+.12,z),dimensions,color_key)''')
s=replace_func(s,'_draw_corridor(corridor:Dictionary) -> void:','_draw_stair(stair:Dictionary) -> void:', '''func _draw_corridor(corridor:Dictionary) -> void:
 var rect:Array=corridor.get("rect",[])
 if rect.size()!=4:return
 var y=float(int(corridor.get("floor",1))-1)*float(manifest.get("shell",{}).get("floor_height_m",3.6))+.07
 var x=float(rect[0]);var z=float(rect[1]);var w=float(rect[2]);var d=float(rect[3])
 _box(Vector3(x+w*.5,y,z+d*.5),Vector3(w,.035,d),"corridor")''')
s=replace_func(s,'_draw_stair(stair:Dictionary) -> void:','_draw_site(site:Dictionary) -> void:', '''func _draw_stair(stair:Dictionary) -> void:
 var rect:Array=stair.get("footprint",stair.get("rect",[]))
 if rect.size()!=4:return
 var x=float(rect[0]);var z=float(rect[1]);var w=float(rect[2]);var d=float(rect[3])
 var portals:Array=stair.get("portals",[])
 var floor_seen={}
 for portal in portals:
  if portal is Dictionary:floor_seen[int(portal.get("floor",1))]=true
 for floor in [1,2]:
  if slice_mode and floor!=active_floor:continue
  if not floor_seen.has(floor):continue
  var y=float(floor-1)*float(manifest.get("shell",{}).get("floor_height_m",3.6))
  # Diagonal stair flight, same portal footprint on each slice; connector ID remains in manifest.
  for i in range(10):
   var t=float(i)/9.0
   var step_y=y+.08+float(i)*.18
   var step_z=z+d*(t*.82+.08)
   _box(Vector3(x+w*.5,step_y,step_z),Vector3(w,.12,d*.085),"stair")
  for portal in portals:
   if not portal is Dictionary or int(portal.get("floor",0))!=floor:continue
   var pos:Array=portal.get("position",[])
   if pos.size()==2:_box(Vector3(float(pos[0]),y+.06,float(pos[1])),Vector3(w,.05,1.4),"observer")''')
s=replace_func(s,'_draw_site(site:Dictionary) -> void:','_draw_routes() -> void:', '''func _draw_site(site:Dictionary) -> void:
 var pos:Array=site.get("position",[])
 if pos.size()!=2:return
 var y=float(int(site.get("floor",1))-1)*float(manifest.get("shell",{}).get("floor_height_m",3.6))+.16
 _box(Vector3(float(pos[0]),y,float(pos[1])),Vector3(.75,.12,.75),"observer")
 _tag(str(site.get("label","公共站点")),Vector3(float(pos[0]),y+1.0,float(pos[1])))

func _draw_obstacle(obstacle:Dictionary) -> void:
 var rect:Array=obstacle.get("rect",[])
 if rect.size()!=4:return
 var floor=int(obstacle.get("floor",1));var y=float(floor-1)*float(manifest.get("shell",{}).get("floor_height_m",3.6))
 var x=float(rect[0]);var z=float(rect[1]);var w=float(rect[2]);var d=float(rect[3]);var h=float(obstacle.get("height",.8))
 _box(Vector3(x+w*.5,y+h*.5,z+d*.5),Vector3(w,h,d),"buffer")

func _draw_routes() -> void:
 var mesh=ImmediateMesh.new()
 var material=StandardMaterial3D.new();material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;material.albedo_color=Color("82c3c1")
 mesh.surface_begin(Mesh.PRIMITIVE_LINES,material)
 var node_map:Dictionary=manifest.get("nodes",{})
 for edge in manifest.get("edges",[]):
  if not edge is Dictionary or not bool(edge.get("public",true)):continue
  var a:Dictionary=node_map.get(str(edge.get("a","")),{});var b:Dictionary=node_map.get(str(edge.get("b","")),{})
  if a.is_empty() or b.is_empty():continue
  if int(a.get("floor",1))!=active_floor or int(b.get("floor",1))!=active_floor:continue
  var pa:Array=a.get("position",[]);var pb:Array=b.get("position",[])
  if pa.size()!=2 or pb.size()!=2:continue
  mesh.surface_add_vertex(Vector3(float(pa[0]),float(a.get("elevation",0.0))+.12,float(pa[1])))
  mesh.surface_add_vertex(Vector3(float(pb[0]),float(b.get("elevation",0.0))+.12,float(pb[1])))
 mesh.surface_end()
 var mi=MeshInstance3D.new();mi.mesh=mesh;model.add_child(mi)''')
p.write_text(s,encoding='utf-8')
print('Adapted renderer for room-graph-v2 primitive geometry.')
