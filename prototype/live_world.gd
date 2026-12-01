extends "res://world_view.gd"
signal actor_selected(person_id: String)
signal station_selected(station_key: String)
## 双击岗位标记：打开这台设施的工单（单击仍然只是"安排岗位"）
signal station_activated(station_key: String)
const PLAN=preload("res://habitat_layout.gd")
const AVATAR=preload("res://voxel_avatar.gd")
const RESIDENT_DRAG_THRESHOLD:=15.0
var people: Dictionary={}
var actor_root: Node3D
var route_node: MeshInstance3D
var station_markers: Dictionary={}
var selected_actor: String=""
var action_wheel:Control
var runtime
var anim_clock: float=0.0
var click_start=Vector2.ZERO
var follow_actor=false
var replay_frame: Dictionary={}
var resident_drag_candidate:=""
var resident_drag_origin:=Vector2.ZERO
var resident_dragging:=false

func _ready() -> void:
 super._ready()
 # A closer, top-down architectural camera makes interiors and circulation legible.
 angle=-0.22
 elevation=1.28
 distance=21.2
 target=Vector3(0,.25,.2)
 _update_camera()

## 挂上 PCG 建筑：相机拉远到能装下自由轮廓 + 两层堆叠
func attach_habitat(h) -> void:
 super.attach_habitat(h)
 if h!=null and h.ready_ok:
  angle=-0.30
  elevation=1.18
  var b: Rect2=h.building_bounds()
  target=Vector3(b.get_center().x,1.4,b.get_center().y)
  distance=clampf(maxf(b.size.x,b.size.y)*1.05,26.0,44.0)
  _update_camera()

## 虚拟平面坐标 → 世界坐标（两层真实堆叠）
func _wpos(p: Vector2) -> Vector3:
 if habitat==null or not habitat.ready_ok:
  return Vector3(p.x,-.12,p.y)
 var w: Dictionary=habitat.world_of(p)
 return Vector3(w.pos.x,w.pos.y-.12,w.pos.z)

func set_preview_floor(f:int) -> void:
 preview_floor=f
 if is_instance_valid(world_root):
  refresh(snapshot)

## 把镜头送到某个平面点位并切到指定层（走楼梯的交互结果）
func focus_point(p: Vector2, floor_i: int) -> void:
 set_preview_floor(floor_i)
 if habitat==null:return
 var w: Dictionary=habitat.world_of(p)
 follow_actor=false
 target=Vector3(w.pos.x,float(w.pos.y)+0.9,w.pos.z)
 distance=16.0
 _update_camera()

func focus_zone(index:int) -> void:
 if habitat==null or not habitat.ready_ok:
  super.focus_zone(index)
  return
 if index<0:
  target=Vector3(2,1.4,0)
  distance=27.5
  _update_camera()
  return
 var c: Vector2=habitat.zone_center(index)
 target=_wpos(c)+Vector3(0,1.3,0)
 distance=13.0
 _update_camera()

func refresh(data: Dictionary) -> void:
 super.refresh(data)
 if runtime!=null:
  _spawn_people()

func bind_ecology(value) -> void:
 runtime=value
 _spawn_people()

func show_recorded_frame(frame: Dictionary) -> void:
 replay_frame=frame.get("actors",{}).duplicate(true)
 sync_actors(0)

func clear_recorded_frame() -> void:
 replay_frame.clear()
 sync_actors(0)

func _part(parent: Node3D,p: Vector3,dimensions: Vector3,key: String,tint: Color) -> MeshInstance3D:
 var m=MeshInstance3D.new()
 m.mesh=mesh_template
 m.position=p
 m.scale=dimensions
 var mat: StandardMaterial3D=material_table[key].duplicate()
 mat.albedo_color=mat.albedo_color*tint
 m.material_override=mat
 parent.add_child(m)
 return m


## 分区名表：给数据栏的房间清单用（与 PCG 的 ZONE_NAMES 顺序一致）
func zone_names() -> Dictionary:
 var out := {}
 var names: Array = []
 if habitat != null:
  names = habitat.ZONE_NAMES
 for i in range(names.size()):
  out[i] = str(names[i])
 return out


## 按任意世界坐标判定分区（规划阶段用：那时 runtime 还没跑起来）
func zone_of_position(p: Vector2) -> int:
    if habitat == null:
        return -1
    var best := -1
    var best_d := 1.0e18
    for zi in range(6):
        if habitat.safe_points(zi).is_empty():
            continue
        var c: Vector2 = habitat.zone_center(zi)
        var d: float = p.distance_squared_to(c)
        if d < best_d:
            best_d = d
            best = zi
    return best


## 角色当前所在分区；用于房间人数统计。
## 关键：zone_center() 对空分区返回 (0,0)，必须先判断该分区是否真的存在，
## 否则所有角色都会被算到第一个"空分区"头上。
func zone_of_actor(id: String) -> int:
 if habitat == null or runtime == null or not runtime.actors.has(id):
  return -1
 var a: Dictionary = runtime.actors[id]
 var raw = a.get("position", [])
 var p: Vector2
 if raw is Vector2:
  p = raw
 elif raw is Array and raw.size() >= 2:
  p = Vector2(float(raw[0]), float(raw[1]))
 else:
  return -1
 var best := -1
 var best_d := 1.0e18
 for zi in range(6):
  if habitat.safe_points(zi).is_empty():
   continue
  var c: Vector2 = habitat.zone_center(zi)
  var d: float = p.distance_squared_to(c)
  if d < best_d:
   best_d = d
   best = zi
 return best

func _spawn_people() -> void:
 if is_instance_valid(actor_root): actor_root.queue_free()
 people.clear()
 station_markers.clear()
 actor_root=Node3D.new()
 world_root.add_child(actor_root)
 for i in range(snapshot.get("residents",[]).size()):
  var p: Dictionary=snapshot.residents[i]
  var body=Node3D.new()
  actor_root.add_child(body)
  var tint: Color=tint_for(i).lightened(.13)
  # 新角色素体：voxel_avatar 骨骼管线（与建筑同倒角体素，走/站/取物由 rig 驱动）
  var av=AVATAR.new()
  body.add_child(av)
  var bs={"fatigue":int(p.get("fatigue",30)),"wellness":int(p.get("wellness",60)),
   "sick":bool(p.get("sick",false)),"injured":bool(p.get("injured",false)),
   "anger":int(p.get("anger",0))}
  if not (p.get("avatar",{}) as Dictionary).is_empty():
   av.build_rig(p.avatar,bs,"idle",0.03)
  else:
   av.build({}, "game", bs)
  var name_tag=Label3D.new()
  name_tag.text=p.name
  name_tag.position=Vector3(0,1.95,0)
  name_tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
  name_tag.font_size=28
  name_tag.pixel_size=.007
  name_tag.modulate=tint.lightened(.3)
  name_tag.outline_size=7
  body.add_child(name_tag)
  var ring=MeshInstance3D.new()
  var torus=TorusMesh.new()
  torus.inner_radius=.32
  torus.outer_radius=.37
  torus.rings=20
  torus.ring_segments=8
  ring.mesh=torus
  ring.position.y=.01
  var glow=StandardMaterial3D.new()
  glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
  glow.albedo_color=Color("c5dbb2")
  ring.material_override=glow
  body.add_child(ring)
  people[p.id]={"root":body,"av":av,"tag":name_tag,"ring":ring,"last":Vector3.ZERO}
  # 分层隔离：预览某一层时，另一层的角色不显示（人是随楼层分开的）
  if preview_floor>0:
   body.visible=_actor_floor(str(p.id))==preview_floor
   name_tag.visible=body.visible
 _spawn_station_markers()
func _actor_floor(id: String) -> int:
 if habitat==null or runtime==null or not runtime.actors.has(id):return 1
 var a: Dictionary=runtime.actors[id]
 var raw=a.get("position",Vector2.ZERO)
 var p:Vector2=raw if raw is Vector2 else Vector2(float(raw[0]),float(raw[1]))
 return habitat.floor_of(p)

func _spawn_station_markers() -> void:
 for key in PLAN.STATIONS:
  var mark=MeshInstance3D.new()
  var cylinder=CylinderMesh.new()
  cylinder.top_radius=.24
  cylinder.bottom_radius=.24
  cylinder.height=.025
  mark.mesh=cylinder
  var pos: Vector2=runtime.layout.station(key)
  mark.position=_wpos(pos)+Vector3(0,.17,0)
  var mat=StandardMaterial3D.new()
  mat.albedo_color=Color("6b9d9a")
  mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
  mark.material_override=mat
  actor_root.add_child(mark)
  station_markers[key]=mark
 route_node=MeshInstance3D.new()
 actor_root.add_child(route_node)
 sync_actors(0)

func sync_actors(delta: float) -> void:
 if runtime==null or not is_instance_valid(actor_root):return
 anim_clock+=delta if not runtime.paused else 0.0
 for id in people:
  if not runtime.actors.has(id):continue
  var a: Dictionary=runtime.actors[id]
  if replay_frame.has(id):
   a=replay_frame[id].duplicate(true)
   a.position=Vector2(float(a.position[0]),float(a.position[1]))
  var visual: Dictionary=people[id]
  var body: Node3D=visual.root
  var dest: Vector3=_wpos(a.position)
  var flat=Vector3(dest.x,body.position.y,dest.z)
  var direction=dest-body.position
  var walking=str(a.status) in ["walking","idle_walk"] and Vector2(a.position.x,a.position.y).distance_to(Vector2(visual.last.x,visual.last.z))>.001
  if walking:
   body.rotation.y=lerp_angle(body.rotation.y,atan2(direction.x,direction.z),minf(1,delta*15))
  visual.last=Vector3(a.position.x,0,a.position.y)
  body.position=dest
  var working=a.status=="working"
  if visual.has("av") and visual.av.rig!=null:
   visual.av.rig.set_state("walk" if walking else ("reach" if working else "idle"))
  visual.ring.visible=id==selected_actor
  # 分层隔离：只显示当前预览层的角色
  if preview_floor>0:
   var flv:int=habitat.floor_of(Vector2(a.position.x,a.position.y)) if habitat!=null else 1
   body.visible=flv==preview_floor
   visual.tag.visible=body.visible
  visual.tag.text=runtime.sim.resident(id).name+("\n"+str(a.label).left(16) if id==selected_actor else "")
 if follow_actor and people.has(selected_actor):
  target=people[selected_actor].root.position+Vector3(0,.5,0)
  _update_camera()
 for key in station_markers:
  var used=0
  for a in runtime.actors.values():
   if a.station==key and a.status=="working":used+=1
  station_markers[key].material_override.albedo_color=Color("dfa876") if used>0 else Color("526e72")

func set_selected(id: String) -> void:
 selected_actor=id
 for pid in people:
  var visual:Dictionary=people[pid]
  visual.ring.visible=pid==id
  if runtime!=null and runtime.actors.has(pid):
   var actor:Dictionary=runtime.actors[pid]
   visual.tag.text=runtime.sim.resident(pid).name+("\n"+str(actor.get("label", "")).left(16) if pid==id else "")

func focus_person(id: String) -> void:
 if not people.has(id):return
 target=people[id].root.position+Vector3(0,.4,0)
 distance=7.2
 _update_camera()

## Project the selected visible resident into the scene control's local coordinates.
func actor_screen_point(id: String) -> Dictionary:
 if not people.has(id) or camera==null or viewport==null or viewport.size.x<=0 or viewport.size.y<=0:return {}
 var body:Node3D=people[id].get("root")
 if not is_instance_valid(body) or not body.is_visible_in_tree():return {}
 var point:=body.global_position+Vector3(0,1.0,0)
 if camera.is_position_behind(point):return {}
 var projected:Vector2=camera.unproject_position(point)
 if not Rect2(Vector2.ZERO,Vector2(viewport.size)).has_point(projected):return {}
 return {"position":projected/Vector2(viewport.size)*size}

func focus_field_route(outbound: PackedVector2Array, delivery: PackedVector2Array, floor_index: int) -> void:
 if outbound.is_empty() or delivery.is_empty():return
 if preview_floor!=floor_index:set_preview_floor(floor_index)
 var first:=_wpos(outbound[-1])
 var bounds:=Rect2(Vector2(first.x,first.z),Vector2.ZERO)
 for leg in [outbound,delivery]:
  for p in leg:
   if habitat!=null and habitat.floor_of(p)!=floor_index:continue
   var v:=_wpos(p)
   bounds=bounds.expand(Vector2(v.x,v.z))
 var center:=bounds.get_center()
 follow_actor=false
 target=Vector3(center.x,first.y+.5,center.y)
 distance=clampf(maxf(bounds.size.x,bounds.size.y)*1.75+6.0,13.0,34.0)
 _update_camera()

func preview_route(path: PackedVector2Array, delivery: PackedVector2Array = PackedVector2Array()) -> void:
 if not is_instance_valid(route_node):return
 if path.is_empty():
  route_node.mesh=null
  return
 if delivery.is_empty() and path.size()<2:
  route_node.mesh=null
  return
 var mesh=ImmediateMesh.new()
 _route_surface(mesh,path,Color("c5eba0"),0.35,not delivery.is_empty())
 if not delivery.is_empty():_route_surface(mesh,delivery,Color("ffd391"),0.40,true)
 route_node.mesh=mesh

func _route_surface(mesh: ImmediateMesh, path: PackedVector2Array, tint: Color, elevation: float, mark_end: bool) -> void:
 var mat=StandardMaterial3D.new()
 mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 mat.albedo_color=tint
 mesh.surface_begin(Mesh.PRIMITIVE_LINES,mat)
 for i in range(1,path.size()):
  if i%2==0:continue
  mesh.surface_add_vertex(_wpos(path[i-1])+Vector3(0,elevation,0))
  mesh.surface_add_vertex(_wpos(path[i])+Vector3(0,elevation,0))
 if mark_end:
  var tip:=_wpos(path[-1])+Vector3(0,elevation,0)
  for pair in [[Vector3(-.45,0,0),Vector3(0,0,-.45)],[Vector3(0,0,-.45),Vector3(.45,0,0)],[Vector3(.45,0,0),Vector3(0,0,.45)],[Vector3(0,0,.45),Vector3(-.45,0,0)]]:
   mesh.surface_add_vertex(tip+pair[0]);mesh.surface_add_vertex(tip+pair[1])
 mesh.surface_end()

func _input(event:InputEvent) -> void:
 if resident_drag_candidate.is_empty() and not resident_dragging:return
 if event is InputEventMouseMotion:
  var local:Vector2=get_global_transform_with_canvas().affine_inverse()*event.position
  if not resident_dragging and local.distance_to(resident_drag_origin)>=RESIDENT_DRAG_THRESHOLD:
   resident_dragging=true
   if is_instance_valid(action_wheel):
    action_wheel.set_wheel_anchor(_actor_projected_for_input(resident_drag_candidate)*size/Vector2(viewport.size),size)
    action_wheel.begin_drag(resident_drag_origin)
  if resident_dragging and is_instance_valid(action_wheel):
   action_wheel.update_drag(local)
   get_viewport().set_input_as_handled()
 elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
  if resident_dragging and is_instance_valid(action_wheel):
   action_wheel.end_drag(get_global_transform_with_canvas().affine_inverse()*event.position)
   get_viewport().set_input_as_handled()
  resident_dragging=false
  resident_drag_candidate=""
 elif event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE and resident_dragging:
  if is_instance_valid(action_wheel):action_wheel.cancel_drag()
  resident_dragging=false
  resident_drag_candidate=""
  get_viewport().set_input_as_handled()

func _gui_input(event: InputEvent) -> void:
 if event is InputEventMouseButton:
  if event.button_index==MOUSE_BUTTON_RIGHT:dragging=event.pressed
  if event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
   var scaled=event.position/size*Vector2(viewport.size)
   var closest:=""
   var best:=30.0
   for id in people:
    if not is_instance_valid(people[id].root) or not people[id].root.is_visible_in_tree():continue
    var pos:Vector2=camera.unproject_position(people[id].root.position+Vector3(0,.8,0))
    var distance_to_actor:=pos.distance_to(scaled)
    if distance_to_actor<best:best=distance_to_actor;closest=str(id)
   resident_drag_candidate=closest
   if not closest.is_empty():
    resident_drag_origin=event.position
    actor_selected.emit(closest)
    accept_event()
    return
   var origin=camera.project_ray_origin(scaled)
   var direction=camera.project_ray_normal(scaled)
   if absf(direction.y)>.001:
    var point=origin+direction*(-origin.y/direction.y)
    var key:=""
    var dist:=1.0
    for k in station_markers:
     var d:float=point.distance_to(station_markers[k].position)
     if d<dist:key=str(k);dist=d
    if not key.is_empty():
     if event.double_click:station_activated.emit(key)
     else:station_selected.emit(key)
  if event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_UP:distance=maxf(5.0,distance-.9);_update_camera()
  if event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_DOWN:distance=minf(36.0,distance+.9);_update_camera()
 if event is InputEventMouseMotion and dragging:
  follow_actor=false
  angle-=event.relative.x*.007
  elevation=clampf(elevation+event.relative.y*.003,.6,1.6)
  _update_camera()

func _actor_projected_for_input(id:String) -> Vector2:
 if not people.has(id) or camera==null:return Vector2.ZERO
 return camera.unproject_position(people[id].root.position+Vector3(0,.8,0))


