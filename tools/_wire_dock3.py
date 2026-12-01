import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\game_shell.gd")
lines = p.read_text(encoding="utf-8").splitlines()


def find(pred, start=0):
    for i in range(start, len(lines)):
        if pred(lines[i]):
            return i
    return -1


f = find(lambda l: l.startswith("func _build_timebar"))
assert f > 0, "timebar not found"

block = '''## 右侧数据栏：8 个数字 + 居民表 + 房间表。
## 宽度 520px：再宽会把 3D 场景压到"主区域"验收线（55%）以下。
func _build_data_dock(parent:Node) -> void:
 data_dock=DOCK.new()
 data_dock.custom_minimum_size.x=520
 data_dock.size_flags_vertical=SIZE_EXPAND_FILL
 parent.add_child(data_dock)
 _dock_rooms=[]
 for r in _dock_room_defs():
  _dock_rooms.append(r)
 data_dock.build(_dock_rooms)
 data_dock.assign_requested.connect(_on_dock_assign)
 data_dock.resident_picked.connect(_select_person)

## 房间清单：优先用场景里的分区；拿不到时退回内置六区
func _dock_room_defs() -> Array:
 var out:Array=[]
 if world!=null and world.has_method("zone_names"):
  var names:Dictionary=world.zone_names()
  for k in names:
   out.append({"id":str(k),"name":str(names[k])})
 if out.is_empty():
  out=[{"id":"private_01","name":"私室"},{"id":"dining_kitchen","name":"餐厨"},
   {"id":"maintenance","name":"维修"},{"id":"archive","name":"档案"},
   {"id":"vestibule_a","name":"门厅"},{"id":"common_court","name":"公区"}]
 return out

func _on_dock_assign(resident_id:String,room_id:String) -> void:
 if not board.has(resident_id):
  board[resident_id]=sim.default_board().get(resident_id,{})
 var row:Dictionary=board.get(resident_id,{})
 row["zone"]=room_id
 board[resident_id]=row
 if sim.state.has("actor_positions"):
  sim.state.actor_positions[resident_id]=room_id
 _notice("已把 %s 派往 %s" % [_resident_name(resident_id),_zone_name(room_id)])
 _select_person(resident_id)
 _refresh_all()
 if world!=null and world.has_method("refresh_people"):
  world.refresh_people()

func _resident_name(id:String) -> String:
 for p in sim.state.residents:
  if str(p.id)==id:return str(p.name)
 return id

func _zone_name(id:String) -> String:
 for z in _dock_rooms:
  if str(z.get("id",""))==id:return str(z.get("name",""))
 return id

func _dock_view() -> Dictionary:
 var res:Array=[]
 for p in sim.state.residents:
  var pid:=str(p.id)
  var pos:=str(sim.state.get("actor_positions",{}).get(pid,""))
  var task:=str((board.get(pid,{}) as Dictionary).get("task",""))
  res.append({"id":pid,"name":str(p.name),"role":str(p.role),
   "role_short":str(p.role).split("_")[0],
   "room":_zone_name(pos) if pos!="" else "—",
   "status":("死亡" if bool(p.dead) else ("病" if bool(p.get("sick",false)) else task)),
   "fatigue":int(p.fatigue),"trust":int(p.trust),
   "sick":bool(p.get("sick",false)),"dead":bool(p.dead)})
 var counts:={}
 for p in sim.state.residents:
  var zid:=str(sim.state.get("actor_positions",{}).get(str(p.id),""))
  if zid!="":counts[zid]=int(counts.get(zid,0))+1
 var pending:=0
 if systems!=null and systems.has_method("pending_events"):
  var ev:Array=systems.pending_events()
  pending=ev.size()
 var trust_sum:=0.0
 for p in sim.state.residents:
  trust_sum+=float(p.trust)
 var n:=maxf(1.0,float(sim.state.residents.size()))
 var morale:=int(100.0*clampf(1.0-float(sim.state.unserved)/maxf(1.0,n*4.0),0.0,1.0))
 return {"kpis":{"round":"%d/%d" % [int(sim.state.turn),int(sim.state.shift)],
   "food":int(sim.state.stock.get("food",0)),
   "water":int(sim.state.stock.get("water",0)),
   "parts":int(sim.state.stock.get("parts",0)),
   "morale":morale,"pending":pending,
   "unmet":int(sim.state.unserved),"trust":"%d" % int(trust_sum/n)},
  "residents":res,"rooms":counts,"selected":str(selected_id)}

func _refresh_dock() -> void:
 if not is_instance_valid(data_dock):return
 data_dock.refresh(_dock_view())

## 快捷键：空格暂停 / 1·2·3 倍速 / Tab 切页 / Esc 关窗 / Enter 开始或下一段
func _unhandled_input(event:InputEvent) -> void:
 if not (event is InputEventKey):
  return
 var k:InputEventKey=event
 if not k.pressed or k.echo:
  return
 match k.keycode:
  KEY_SPACE:
   playing=not playing
   _notice("已暂停" if not playing else "继续")
   get_viewport().set_input_as_handled()
  KEY_1:
   _set_speed(0.5)
   get_viewport().set_input_as_handled()
  KEY_2:
   _set_speed(1.0)
   get_viewport().set_input_as_handled()
  KEY_3:
   _set_speed(2.0)
   get_viewport().set_input_as_handled()
  KEY_TAB:
   _cycle_tab(1)
   get_viewport().set_input_as_handled()
  KEY_ESCAPE:
   if is_instance_valid(modal_layer) and modal_layer.get_child_count()>0:
    _close_modal()
    get_viewport().set_input_as_handled()
  KEY_ENTER, KEY_KP_ENTER:
   if is_instance_valid(next_button) and next_button.visible:
    next_button.pressed.emit()
    get_viewport().set_input_as_handled()
   elif is_instance_valid(begin_button) and begin_button.visible:
    begin_button.pressed.emit()
    get_viewport().set_input_as_handled()

func _set_speed(v:float) -> void:
 if ecology!=null and "speed" in ecology:
  ecology.speed=v
 _notice("倍速 %.1fx" % v)

func _cycle_tab(dir:int) -> void:
 if not is_instance_valid(main_tabs):return
 var n:=main_tabs.get_tab_count()
 if n<=0:return
 main_tabs.current_tab=(main_tabs.current_tab+dir+n)%n

'''
lines[f:f] = block.splitlines()

# _refresh_all 末尾调用
r = find(lambda l: l.startswith("func _refresh_all"))
assert r > 0
r_end = find(lambda l: l.startswith("func "), r + 1)
assert r_end > r
tail = r_end - 1
while tail > r and lines[tail].strip() == "":
    tail -= 1
lines.insert(tail + 1, " _refresh_dock()")

p.write_text("\n".join(lines) + "\n", encoding="utf-8")
print("dock methods added; lines:", len(lines))