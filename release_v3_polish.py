from pathlib import Path
R=Path(r'D:\shift-pixel\prototype')
def replace_one(s,old,new):
    assert s.count(old)==1, (old[:100],s.count(old))
    return s.replace(old,new,1)
def replace_func(s,start,next_func,body):
    a=s.index('func '+start)
    b=s.index('\nfunc '+next_func,a)
    return s[:a]+body.rstrip()+'\n'+s[b:]
# Preserve exact valid save coordinates, resolve corridor jams with occupied-cell A*.
p=R/'ecology_runtime.gd';s=p.read_text(encoding='utf-8')
s=replace_one(s,'   var pos=layout.nearest(Vector2(float(raw[0]),float(raw[1]))) if raw.size()==2 else layout.start_position(i)','   var pos=Vector2(float(raw[0]),float(raw[1])) if raw.size()==2 else layout.start_position(i)\n   if not layout.walkable(pos):pos=layout.nearest(pos)')
s=replace_one(s,'  var slots={}\n  for p in sim.state.residents:','  var slots={}\n  var reserved_targets:Array=[]\n  for p in sim.state.residents:') if '  var slots={}\n  for p in sim.state.residents:' in s else replace_one(s,' var slots={}\n for p in sim.state.residents:',' var slots={}\n var reserved_targets:Array=[]\n for p in sim.state.residents:')
s=replace_one(s,'   target=layout.nearest(target+Vector2(float(index%2)*.5,float(int(index/2))*.42))','   target=_free_station_slot(target,index,reserved_targets)\n   reserved_targets.append(target)')
s=replace_one(s,'if a.wait>1.2 and (str(a.id)>blocker or str(actors[blocker].status) not in ["walking","idle_walk"]):_yield(a)','if a.wait>.7:\n    if not _route_around_people(a) and (str(a.id)>blocker or str(actors[blocker].status) not in ["walking","idle_walk"]):_yield(a)')
insert='''func _free_station_slot(base:Vector2,index:int,reserved:Array) -> Vector2:
 var options:Array=[base]
 for offset in [Vector2(.5,0),Vector2(-.5,0),Vector2(0,.5),Vector2(0,-.5),Vector2(.5,.5),Vector2(-.5,.5),Vector2(.75,0),Vector2(-.75,0)]:
  var p:Vector2=layout.nearest(base+offset)
  if p.distance_to(base)<=1.0 and not options.has(p):options.append(p)
 for p in options:
  var available=true
  for other in reserved:
   if p.distance_to(other)<.42:available=false
  if available:return p
 return base

func _route_around_people(a:Dictionary) -> bool:
 var grid:AStarGrid2D=layout.grid
 var start:Vector2i=layout.cell(layout.nearest(a.position))
 var goal:Vector2i=layout.cell(a.target)
 var temporarily_blocked:Array=[]
 for id in actors:
  if id==a.id:continue
  var center:Vector2i=layout.cell(actors[id].position)
  for dx in range(-2,3):
   for dy in range(-2,3):
    var cell:Vector2i=center+Vector2i(dx,dy)
    if cell==start or not grid.is_in_boundsv(cell) or grid.is_point_solid(cell):continue
    if grid.get_point_position(cell).distance_to(actors[id].position)>.36:continue
    grid.set_point_solid(cell,true)
    temporarily_blocked.append(cell)
 var path:PackedVector2Array=grid.get_point_path(start,goal)
 for cell in temporarily_blocked:grid.set_point_solid(cell,false)
 if path.size()<2:return false
 a.path=path
 a.cursor=0
 a.wait=0.0
 a.label="绕过占用 / 重新寻路"
 return true

'''
s=s.replace('func _yield(a: Dictionary) -> void:',insert+'func _yield(a: Dictionary) -> void:',1)
# Ensure a continuous point never steps into a blocked static cell between waypoints.
s=replace_one(s,'  var next: Vector2=a.position.move_toward(goal,1.65*dt)\n  var blocker=','  var next: Vector2=a.position.move_toward(goal,1.65*dt)\n  if not layout.walkable(next):\n   a.path=layout.path(a.position,a.target)\n   a.cursor=0\n   return\n  var blocker=') if '  var next: Vector2=a.position.move_toward(goal,1.65*dt)\n  var blocker=' in s else replace_one(s,' var next: Vector2=a.position.move_toward(goal,1.65*dt)\n var blocker=',' var next: Vector2=a.position.move_toward(goal,1.65*dt)\n if not layout.walkable(next):\n  a.path=layout.path(a.position,a.target)\n  a.cursor=0\n  return\n var blocker=')
p.write_text(s,encoding='utf-8')
# Focus the scene, not empty margins; match the overview/reset camera.
p=R/'live_world.gd';s=p.read_text(encoding='utf-8')
s=replace_one(s,' distance=21.2',' distance=16.8')
s=replace_one(s,'func focus_person(id: String) -> void:', '''func focus_zone(index:int) -> void:
 super.focus_zone(index)
 if index<0:
  distance=16.8
  target=Vector3(0,.25,.2)
  _update_camera()

func focus_person(id: String) -> void:''')
s=replace_one(s,'   name_tag.font_size=28','   name_tag.font_size=32')
p.write_text(s,encoding='utf-8')
# Persist the actual draft plan and viewport selection, not just the last executed plan.
p=R/'game_shell.gd';s=p.read_text(encoding='utf-8')
s=replace_one(s,'var current_events:Array=[]','var current_events:Array=[]\nvar save_path:String="user://shift_save.json"')
s=replace_one(s,' sim.state.tutorial=guide.payload()\n var error=sim.save_game()',' sim.state.tutorial=guide.payload()\n sim.state.draft_board=board.duplicate(true)\n sim.state.selected_resident=selected_id\n var error=sim.save_game(save_path)')
s=replace_one(s,' var error=sim.load_game()',' var error=sim.load_game(save_path)')
s=replace_one(s,' board=sim.state.get("last_board",sim.default_board()).duplicate(true)',' board=sim.state.get("draft_board",sim.state.get("last_board",sim.default_board())).duplicate(true)')
s=replace_one(s,' _close_modal();_refresh_all();_select_person("lin",false)',' _close_modal();_restore_present();_refresh_all();_select_person(str(sim.state.get("selected_resident","lin")),false)')
# Keep tutorial observation action as selecting the actual event; no manual test shortcuts.
# Current interaction already does this, so do not change the teaching contract mid-release.
p.write_text(s,encoding='utf-8')
print('Release navigation, camera and draft persistence fixes applied.')
