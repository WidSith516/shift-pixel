extends SubViewportContainer
## Independent room-graph viewer. Does not mutate v0.3 gameplay state.
const GEOMETRY=preload("res://voxel_geometry.gd")
const CHUNK=preload("res://voxel_chunk.gd")
const DETAIL=preload("res://voxel_detail.gd")
var viewport:SubViewport
var world:Node3D
var model:Node3D
var camera:Camera3D
var chunk
var mesh_template:ArrayMesh
var palette:Dictionary={}
var manifest:Dictionary={}
var active_floor:int=1
var slice_mode:bool=true
var show_routes:bool=true
var show_privacy:bool=true
var orbit_angle:float=-.48
var camera_zoom:float=32.0
var camera_drag:=false
var labels:Array=[]
const ROOM_COLORS={"public":"#829887","permission":"#ba9c6f","restricted":"#a98175","private":"#7896a0","threshold":"#b2aa8b"}

func _ready() -> void:
 stretch=true
 mouse_filter=Control.MOUSE_FILTER_STOP
 custom_minimum_size=Vector2(620,420)
 viewport=SubViewport.new()
 viewport.size=Vector2i(1200,760)
 viewport.own_world_3d=true
 viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 add_child(viewport)
 world=Node3D.new();viewport.add_child(world)
 var env_node=WorldEnvironment.new()
 var env=Environment.new()
 env.background_mode=Environment.BG_COLOR
 env.background_color=Color("0b141a")
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.ambient_light_color=Color("84958e")
 env.ambient_light_energy=.65
 env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
 env_node.environment=env
 world.add_child(env_node)
 var sun=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-48,-32,0);sun.light_energy=1.1;sun.shadow_enabled=true;world.add_child(sun)
 var fill=DirectionalLight3D.new();fill.rotation_degrees=Vector3(-24,148,0);fill.light_color=Color("87a5b5");fill.light_energy=.22;world.add_child(fill)
 camera=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.near=.1;camera.far=150.0;world.add_child(camera)
 # 倒角 + 缝线：让相邻体素之间有可见沟，避免整面墙像单块板
 mesh_template=DETAIL.build_mesh(.018,.006)
 # PBR：建筑类用程序化贴图，覆盖层保持纯色无光照
 var matlib=preload("res://material_library.gd").new()
 var pbr=matlib.make()
 # material_library 的 key 是材质族名：concrete/wall/floor/steel/paint/cloth/paper/rubber
 var pbr_for={"floor":"floor","wall":"wall","trim":"concrete","corridor":"floor","stair":"steel","door":"paint","buffer":"concrete"}
 for key in ["floor","wall","trim","public","permission","restricted","private","threshold","corridor","stair","door","route","observer","buffer","cap_public","cap_permission","cap_private","cap_threshold"]:
  var mat:StandardMaterial3D
  if pbr_for.has(key) and pbr.has(str(pbr_for[key])):
   # 复用程序化 PBR 材质，但改 tint 以区分功能
   mat=(pbr[str(pbr_for[key])] as StandardMaterial3D).duplicate()
   var base: Variant = Color(ROOM_COLORS.get(key,"#768884")) if ROOM_COLORS.has(key) else _palette_color(key)
   mat.albedo_color=base
  else:
   mat=StandardMaterial3D.new()
   mat.albedo_color=Color(ROOM_COLORS.get(key,"#768884")) if ROOM_COLORS.has(key) else _palette_color(key)
  if key in ["route","observer","cap_public","cap_permission","cap_private","cap_threshold"]:
   mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
  palette[key]=mat
 _update_camera()

func _palette_color(key:String) -> Color:
 var colors={"floor":"#4b5b5a","wall":"#a9b4a8","trim":"#71817c","corridor":"#7d8e89","stair":"#91b4b2","door":"#d5bc87","route":"#7ec0c1","observer":"#e3c887","buffer":"#596c68","cap_public":"#9fd0b8","cap_permission":"#e5c07f","cap_private":"#e2a19b","cap_threshold":"#e6d39a"}
 return Color(colors.get(key,"#71827d"))

func draw_graph(data:Dictionary) -> void:
 manifest=data.duplicate(true)
 _rebuild()

func set_floor(value:int,cut:bool=true) -> void:
 active_floor=clampi(value,1,2)
 slice_mode=cut
 _rebuild()

func set_route_overlay(enabled:bool) -> void:
 show_routes=enabled
 _rebuild()

func set_camera_preset(preset_name:String) -> void:
 match preset_name:
  "top":orbit_angle=0.0;camera_zoom=30.0
  "iso":orbit_angle=-.48;camera_zoom=32.0
  "close":orbit_angle=-.95;camera_zoom=22.0
 _update_camera()

func set_privacy_overlay(enabled:bool) -> void:
 show_privacy=enabled
 _rebuild()

func _rebuild() -> void:
 if world==null or manifest.is_empty():return
 if is_instance_valid(model):world.remove_child(model);model.queue_free()
 model=Node3D.new();world.add_child(model)
 chunk=CHUNK.new();chunk.configure(mesh_template,palette);model.add_child(chunk)
 labels.clear()
 var floor_count=2
 var floors_data=manifest.get("floors",2)
 if floors_data is int:floor_count=int(floors_data)
 var floor_records:Array=[]
 if manifest.get("floor_manifest",[]) is Array and not manifest.get("floor_manifest",[]).is_empty():floor_records=manifest.floor_manifest
 else:
  for floor_index in range(1,floor_count+1):floor_records.append({"index":floor_index})
 for floor in floor_records:
  if floor is Dictionary and (not slice_mode or int(floor.get("index",1))==active_floor):_draw_floor_plate(int(floor.get("index",1)),manifest.get("shell",{}))
 for room in manifest.get("rooms",manifest.get("rooms_manifest",[])):
  if room is Dictionary and (not slice_mode or int(room.get("floor",1))==active_floor):_draw_room(room)
 for corridor in manifest.get("corridors",[]):
  if corridor is Dictionary and (not slice_mode or int(corridor.get("floor",1))==active_floor):_draw_corridor(corridor)
 # 生活杂物与建筑构件
 _draw_fixtures()
 _draw_clutter()
 for obstacle in manifest.get("obstacles",[]):
  if obstacle is Dictionary and (not slice_mode or int(obstacle.get("floor",1))==active_floor):_draw_obstacle(obstacle)
 for stair in manifest.get("stairs",[]):_draw_stair(stair)
 for site in manifest.get("sites",[]):
  if site is Dictionary and (not slice_mode or int(site.get("floor",1))==active_floor):_draw_site(site)
 var observer=manifest.get("observer",{})
 if observer is Dictionary and not observer.is_empty() and (not slice_mode or int(observer.get("floor",1))==active_floor):_draw_site(observer)
 for hotspot in manifest.get("hotspots",[]):
  if hotspot is Dictionary and (not slice_mode or int(hotspot.get("floor",1))==active_floor):_draw_hotspot(hotspot)
 if show_routes:_draw_routes()
 chunk.commit()

func _draw_floor_plate(floor:int,shell:Dictionary) -> void:
 var rect:Array=shell.get("rect",[-24.0,-20.0,48.0,40.0])
 if rect.size()!=4:return
 var x=float(rect[0]);var z=float(rect[1]);var w=float(rect[2]);var d=float(rect[3])
 var y=float(floor-1)*float(manifest.get("shell",{}).get("floor_height_m",3.6))-.18
 _box(Vector3(x+w*.5,y,z+d*.5),Vector3(w,.22,d),"floor")
 _box(Vector3(x+w*.5,y-.13,z+d*.5),Vector3(w+.4,.08,d+.4),"trim")

func _draw_room(room:Dictionary) -> void:
 var rect:Array=room.get("rect",[])
 if rect.size()!=4:return
 var floor=int(room.get("floor",1));var y=float(floor-1)*float(manifest.get("shell",{}).get("floor_height_m",manifest.get("floor_height_m",3.6)))
 var x=float(rect[0]);var z=float(rect[1]);var width=float(rect[2]);var depth=float(rect[3])
 var privacy=str(room.get("privacy","public"));var key="private" if privacy=="private" else ("threshold" if privacy=="threshold" else ("restricted" if privacy in ["restricted","permission"] else "public"))
 var label=Label3D.new();label.text=str(room.get("label",room.get("id","room")));label.font_size=23;label.pixel_size=.0065;label.position=Vector3(x+width*.5,y+2.65,z+depth*.5);label.billboard=BaseMaterial3D.BILLBOARD_ENABLED;label.modulate=palette[key].albedo_color.lightened(.23);label.outline_size=5;label.outline_modulate=Color("101820");model.add_child(label);labels.append(label)
 _box(Vector3(x+width*.5,y+.015,z+depth*.5),Vector3(width,.06,depth),key)
 var cuts:Array=room.get("doors",[]).duplicate(true)
 for opening_value in room.get("openings",[]):
  if not opening_value is Dictionary:continue
  var opening:Dictionary=opening_value
  cuts.append({"id":str(opening.get("source_door_id","")),"wall":str(opening.get("wall","")),"center":opening.get("center",[]),"width":float(opening.get("width",1.0)),"kind":"threshold_opening","public":false})
 _walls_v2_doors(cuts,Vector2(x,z),y,width,depth,key)
 if show_privacy and privacy in ["private","threshold","permission"]:
  _privacy_cap(room,Vector2(x,z),y,width,depth)
  for door in room.get("doors",[]):_door_badge_v2(door,y)

func _privacy_cap(room:Dictionary,origin:Vector2,y:float,w:float,d:float) -> void:
 var key:String="cap_"+str(room.get("privacy","public"))
 var h:float=2.74;var t:float=.22
 _box(Vector3(origin.x+w*.5,y+h,origin.y),Vector3(w+t,t*.6,t),key)
 _box(Vector3(origin.x+w*.5,y+h,origin.y+d),Vector3(w+t,t*.6,t),key)
 _box(Vector3(origin.x,y+h,origin.y+d*.5),Vector3(t,t*.6,d+t),key)
 _box(Vector3(origin.x+w,y+h,origin.y+d*.5),Vector3(t,t*.6,d+t),key)

func _door_offset(door:Dictionary,wall:String,origin:Vector2,width:float,depth:float) -> float:
 var center:Array=door.get("center",[])
 if center.size()==2:
  return float(center[0])-origin.x if wall in ["n","s"] else float(center[1])-origin.y
 return float(door.get("offset",0.0))

func _walls_v2_doors(doors:Array,origin:Vector2,y:float,w:float,d:float,key:String) -> void:
 var h=2.65;var t=.16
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
 _box(Vector3(x,y+.12,z),dimensions,color_key)

func _walls(room:Dictionary,c:Vector2,y:float,w:float,d:float,key:String) -> void:
 var h=2.65;var t=.16
 var doors:Array=room.get("doors",[])
 _wall_side(room,doors,"north",Vector3(c.x,y+h*.5,c.y-d*.5),w,h,t,Vector3(1,0,0),key)
 _wall_side(room,doors,"south",Vector3(c.x,y+h*.5,c.y+d*.5),w,h,t,Vector3(1,0,0),key)
 _wall_side(room,doors,"west",Vector3(c.x-w*.5,y+h*.5,c.y),d,h,t,Vector3(0,0,1),key)
 _wall_side(room,doors,"east",Vector3(c.x+w*.5,y+h*.5,c.y),d,h,t,Vector3(0,0,1),key)

func _wall_side(room:Dictionary,doors:Array,side:String,center:Vector3,length:float,height:float,thick:float,axis:Vector3,key:String) -> void:
 var intervals:Array=[]
 for door in doors:
  if not door is Dictionary or str(door.get("wall",""))!=side:continue
  var off=float(door.get("offset_m",0.0));var width=float(door.get("width_m",1.0))
  intervals.append(Vector2(off-width*.5,off+width*.5))
 intervals.sort_custom(func(a,b):return a.x<b.x)
 var cursor=-length*.5
 for interval in intervals:
  var left=clampf(float(interval.x),-length*.5,length*.5);var right=clampf(float(interval.y),-length*.5,length*.5)
  if left>cursor:_wall_piece(center,axis,cursor,left,height,thick,key)
  if right>left:
   var pos=center+axis*((left+right)*.5)+Vector3(0,-height*.26,0)
   _box(pos,Vector3(absf(axis.x)*(right-left)+thick,height*.48,absf(axis.z)*(right-left)+thick),"door")
  cursor=maxf(cursor,right)
 if cursor<length*.5:_wall_piece(center,axis,cursor,length*.5,height,thick,key)

func _wall_piece(center:Vector3,axis:Vector3,a:float,b:float,h:float,t:float,key:String) -> void:
 var length=b-a
 var pos=center+axis*((a+b)*.5)
 var size=Vector3(length,h,t) if axis.x!=0 else Vector3(t,h,length)
 _box(pos,size,key)

func _door_badges(room:Dictionary,c:Vector2,y:float,w:float,d:float) -> void:
 for door in room.get("doors",[]):
  if not door is Dictionary:continue
  var wall=str(door.get("wall","north"));var off=float(door.get("offset_m",0.0))
  var pos=Vector3(c.x+off,y+.12,c.y-d*.5) if wall=="north" else (Vector3(c.x+off,y+.12,c.y+d*.5) if wall=="south" else (Vector3(c.x-w*.5,y+.12,c.y+off) if wall=="west" else Vector3(c.x+w*.5,y+.12,c.y+off)))
  _box(pos,Vector3(.38,.12,.38),"observer" if bool(door.get("consent_required",false)) else "door")

func _draw_corridor(corridor:Dictionary) -> void:
 var rect:Array=corridor.get("rect",[])
 if rect.size()!=4:return
 var y=float(int(corridor.get("floor",1))-1)*float(manifest.get("shell",{}).get("floor_height_m",3.6))+.07
 var x=float(rect[0]);var z=float(rect[1]);var w=float(rect[2]);var d=float(rect[3])
 _box(Vector3(x+w*.5,y,z+d*.5),Vector3(w,.035,d),"corridor")

func _draw_stair(stair:Dictionary) -> void:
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
   if pos.size()==2:_box(Vector3(float(pos[0]),y+.06,float(pos[1])),Vector3(w,.05,1.4),"observer")

func _draw_site(site:Dictionary) -> void:
 var pos:Array=site.get("position",[])
 if pos.size()!=2:return
 var y=float(int(site.get("floor",1))-1)*float(manifest.get("shell",{}).get("floor_height_m",3.6))+.16
 _box(Vector3(float(pos[0]),y,float(pos[1])),Vector3(.75,.12,.75),"observer")
 _tag(str(site.get("label","公共站点")),Vector3(float(pos[0]),y+1.0,float(pos[1])))

func _draw_hotspot(hotspot:Dictionary) -> void:
 var pos:Array=hotspot.get("position",[])
 if pos.size()!=2:return
 var y=float(int(hotspot.get("floor",1))-1)*float(manifest.get("shell",{}).get("floor_height_m",3.6))+.12
 var size=.72 if str(hotspot.get("room_id",""))!="" else .95
 _box(Vector3(float(pos[0]),y,float(pos[1])),Vector3(size,.08,size),"observer")
 if show_privacy:_tag("%s / ×%d" % [str(hotspot.get("id","热点")),int(hotspot.get("capacity",1))],Vector3(float(pos[0]),y+.65,float(pos[1])))


## 生活杂物：每个房间按类型放 2–3 件，位置按 room_id 哈希确定（同 Seed 稳定）。
func _draw_clutter() -> void:
 var LIB=preload("res://voxel_asset_library.gd")
 var kinds_by_room={
  "dining_kitchen":["bucket","crate","cup"],
  "storage":["crate","toolbox","bucket"],
  "maintenance":["toolbox","pipe","crate"],
  "archive":["paper_stack","paper_stack","cup"],
  "display":["paper_stack","crate"],
  "maker":["toolbox","crate","bucket"],
  "lounge":["cup","laundry","crate"],
  "reading":["paper_stack","cup"],
  "movement":["bucket","crate"],
  "common_court":["cup","laundry","crate"],
 }
 for room in manifest.get("rooms",[]):
  var rid: Variant = str(room.get("id",""))
  var fl: Variant = int(room.get("floor",1))
  if slice_mode and fl!=active_floor:continue
  var kinds: Array = kinds_by_room.get(rid, [])
  if kinds.is_empty():continue
  var rect:Array=room.get("rect",[])
  if rect.size()!=4:continue
  var rx:=float(rect[0]);var rz:=float(rect[1]);var rw:=float(rect[2]);var rd:=float(rect[3])
  var y: Variant = float(fl-1)*float(manifest.get("shell",{}).get("floor_height_m",3.6))
  for i in range(kinds.size()):
   var kind: String = str(kinds[i])
   var h: int = abs((rid+"_"+kind+str(i)).hash())
   var px: float = rx+0.6+fmod(float(h),maxf(0.1,rw-1.2))
   var pz: float = rz+0.6+fmod(float(h/7),maxf(0.1,rd-1.2))
   var parts: Array = _prop_parts(LIB,kind,h)
   for pt in parts:
    var pc:Vector3=pt.center
    var ps:Vector3=pt.size
    _box(Vector3(px+pc.x,y+pc.y,pz+pc.z),ps,_family_key(str(pt.get("family","plastic"))))

func _prop_parts(LIB,kind:String,seed_value:int) -> Array:
 match kind:
  "bucket": return LIB.bucket(seed_value%97,0.5)
  "crate": return LIB.crate(seed_value%89,0.45)
  "laundry": return LIB.laundry(seed_value%83,0.6)
  "paper_stack": return LIB.paper_stack(seed_value%79,0.3)
  "toolbox": return LIB.toolbox(seed_value%73,0.5)
  "cup": return LIB.cup(seed_value%71,0.4)
  "pipe": return LIB.pipe_run(1.2,seed_value%67,0.4)
 return []

## 建筑构件：门框、窗、吊灯
func _draw_fixtures() -> void:
 var LIB=preload("res://voxel_asset_library.gd")
 for room in manifest.get("rooms",[]):
  var fl: Variant = int(room.get("floor",1))
  if slice_mode and fl!=active_floor:continue
  var rect:Array=room.get("rect",[])
  if rect.size()!=4:continue
  var rx:=float(rect[0]);var rz:=float(rect[1]);var rw:=float(rect[2]);var rd:=float(rect[3])
  var room_h: int = abs(str(room.get("id","")).hash())
  var y: float = float(fl-1)*float(manifest.get("shell",{}).get("floor_height_m",3.6))
  var h: Variant = abs(str(room.get("id","")).hash())
  var lamp:Array=LIB.ceiling_lamp(room_h%61,0.25)
  for pt in lamp:
   var pc:Vector3=pt.center
   _box(Vector3(rx+rw*0.5+pc.x,y+3.4+pc.y,rz+rd*0.5+pc.z),pt.size,_family_key(str(pt.get("family","metal"))))
  # 门框：在门的墙位置
  for d in room.get("doors",[]):
   var c:Array=d.get("center",[])
   if c.size()!=2:continue
   var dx:=float(c[0]);var dz:=float(c[1])
   var df: Array = LIB.door_frame(1.0,2.1,0.12,room_h%53,0.45)
   for pt in df:
    var pc2:Vector3=pt.center
    _box(Vector3(dx+pc2.x,y+pc2.y,dz+pc2.z),pt.size,_family_key(str(pt.get("family","painted"))))

func _draw_obstacle(obstacle:Dictionary) -> void:
 var rect:Array=obstacle.get("rect",[])
 if rect.size()!=4:return
 var floor=int(obstacle.get("floor",1))
 var y=float(floor-1)*float(manifest.get("shell",{}).get("floor_height_m",3.6))
 var x=float(rect[0]);var z=float(rect[1]);var w=float(rect[2]);var d=float(rect[3])
 var kind=str(obstacle.get("kind",""))
 var variant=int(obstacle.get("variant",0))
 var parts:Array=_voxel_parts_for(kind,w,d,variant)
 if parts.is_empty():
  # 未知类型：退回单块（不再用统一的 buffer 色，用一个中性色）
  _box(Vector3(x+w*.5,y+float(obstacle.get("height",.8))*.5,z+d*.5),
   Vector3(w,float(obstacle.get("height",.8)),d),"buffer")
  return
 # 按资产件逐块画。原点在资产中心的地面。
 var cx:float=x+w*.5
 var cz:float=z+d*.5
 for part in parts:
  var pc:Vector3=part.center
  var ps:Vector3=part.size
  var fam: Variant = str(part.get("family","wood"))
  var wear: Variant = float(part.get("wear",0.3))
  var key:=_family_key(fam)
  _box(Vector3(cx+pc.x,y+pc.y,cz+pc.z),ps,key)

## 家具类型 → 体素资产
func _voxel_parts_for(kind:String,w:float,d:float,variant:int) -> Array:
 var LIB=preload("res://voxel_asset_library.gd")
 match kind:
  "bed":
   return LIB.bed(maxf(1.8,minf(2.1,maxf(w,d))),minf(w,d),variant*131+7,0.35+float(variant)*0.08)
  "desk":
   return LIB.desk(maxf(0.9,w),maxf(0.5,d),0.75,variant*97+11,0.30+float(variant)*0.06)
  "shelf":
   return LIB.shelf(maxf(0.8,w),maxf(0.3,d),1.8,variant*73+13,0.28+float(variant)*0.07)
  "counter":
   return LIB.counter(maxf(1.2,w),maxf(0.5,d),0.95,variant*59+17,0.40+float(variant)*0.08)
  "storage":
   return LIB.storage(maxf(0.7,w),maxf(0.4,d),1.6,variant*47+19,0.35+float(variant)*0.07)
  "bench":
   return LIB.bench(maxf(1.0,w),maxf(0.3,d),0.45,variant*31+23,0.45+float(variant)*0.09)
  "table":
   return LIB.table(maxf(0.7,w),maxf(0.7,d),0.72,variant*29+29,0.35+float(variant)*0.06)
 return []

## 材质族 → 调色板 key（灰盒现有配色）
func _family_key(fam:String) -> String:
 match fam:
  "wood": return "trim"
  "metal": return "trim"
  "painted": return "buffer"
  "cloth": return "private"
  "paper": return "floor"
  "plastic": return "corridor"
  "concrete": return "wall"
 return "buffer"

func _draw_routes() -> void:
 var floor_height=float(manifest.get("shell",{}).get("floor_height_m",3.6))
 for corridor in manifest.get("corridors",[]):
  if not corridor is Dictionary:continue
  var floor_index=int(corridor.get("floor",1))
  if slice_mode and floor_index!=active_floor:continue
  if not bool(corridor.get("public",true)):continue
  var rect:Array=corridor.get("rect",[])
  if rect.size()!=4:continue
  var x=float(rect[0]);var z=float(rect[1]);var w=float(rect[2]);var d=float(rect[3])
  var y=float(floor_index-1)*floor_height+.14
  var along_x=w>=d
  var long_side=w if along_x else d
  var short_side=.18
  var ribbon_size=Vector3(long_side*.96,.05,short_side) if along_x else Vector3(short_side,.05,long_side*.96)
  var ribbon=MeshInstance3D.new();ribbon.mesh=mesh_template;ribbon.position=Vector3(x+w*.5,y,z+d*.5);ribbon.scale=ribbon_size;ribbon.material_override=palette.route;model.add_child(ribbon)
 # Stair approach links: short bars from each ring corridor to its landing.
 for stair in manifest.get("stairs",[]):
  for portal_value in stair.get("portals",[]):
   var portal:Dictionary=portal_value
   var floor_index=int(portal.get("floor",1))
   if slice_mode and floor_index!=active_floor:continue
   var pos:Array=portal.get("position",[])
   if pos.size()!=2:continue
   var y=float(floor_index-1)*floor_height+.14
   _box(Vector3(float(pos[0]),y,float(pos[1])),Vector3(1.2,.05,.5),"route")


func _box(pos:Vector3,dimensions:Vector3,key:String) -> void:
 var instance=MeshInstance3D.new();instance.mesh=mesh_template;instance.position=pos;instance.scale=dimensions;instance.material_override=palette.get(key,palette.wall);model.add_child(instance)

func _tag(text:String,pos:Vector3) -> void:
 var label=Label3D.new();label.text=text;label.position=pos;label.font_size=23;label.pixel_size=.007;label.billboard=BaseMaterial3D.BILLBOARD_ENABLED;label.outline_size=5;model.add_child(label);labels.append(label)

func _update_camera() -> void:
 if camera==null:return
 var shell:Dictionary=manifest.get("shell",{})
 var width=float(shell.get("width_m",32.0));var depth=float(shell.get("depth_m",28.0));var floor_h=float(shell.get("floor_height_m",3.6))
 var target_y=float(active_floor-1)*floor_h
 var target=Vector3(0,target_y,0)
 camera.size=camera_zoom
 camera.position=target+Vector3(sin(orbit_angle)*24.0,22.0,cos(orbit_angle)*24.0)
 camera.look_at(target)

func _gui_input(event:InputEvent) -> void:
 if event is InputEventMouseButton:
  if event.button_index==MOUSE_BUTTON_RIGHT:camera_drag=event.pressed;accept_event()
  if event.button_index==MOUSE_BUTTON_WHEEL_UP and event.pressed:camera_zoom=maxf(18,camera_zoom-1.5);_update_camera();accept_event()
  if event.button_index==MOUSE_BUTTON_WHEEL_DOWN and event.pressed:camera_zoom=minf(55,camera_zoom+1.5);_update_camera();accept_event()
 if event is InputEventMouseMotion and camera_drag:
  orbit_angle-=event.relative.x*.006
  _update_camera()
