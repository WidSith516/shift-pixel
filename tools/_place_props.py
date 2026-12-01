from pathlib import Path
# 在灰盒里把生活杂物按房间类型摆进去
p = Path(r"D:\shift-pixel\prototype\graybox_3d_view.gd")
src = p.read_text(encoding="utf-8")

# 1) 在 _rebuild 里加杂物绘制
old = ''' for obstacle in manifest.get("obstacles",[]):'''
new = ''' # 生活杂物：按房间类型摆放，作为资源点的视觉载体
 _draw_clutter()
 for obstacle in manifest.get("obstacles",[]):'''
if old in src:
    src = src.replace(old, new, 1)
    print("clutter call added")
else:
    print("A NOT FOUND")

# 2) 加 _draw_clutter 与 _draw_parts
fn = '''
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
  var rid:=str(room.get("id",""))
  var fl:=int(room.get("floor",1))
  if slice_mode and fl!=active_floor:continue
  var kinds:Array=kinds_by_room.get(rid,[])
  if kinds.is_empty():continue
  var rect:Array=room.get("rect",[])
  if rect.size()!=4:continue
  var rx:=float(rect[0]);var rz:=float(rect[1]);var rw:=float(rect[2]);var rd:=float(rect[3])
  var y:=float(fl-1)*float(manifest.get("shell",{}).get("floor_height_m",3.6))
  for i in range(kinds.size()):
   var kind:=str(kinds[i])
   var h:=abs((rid+"_"+kind+str(i)).hash())
   var px:=rx+0.6+fmod(float(h),maxf(0.1,rw-1.2))
   var pz:=rz+0.6+fmod(float(h/7),maxf(0.1,rd-1.2))
   var parts:Array=_prop_parts(LIB,kind,h)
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
  var fl:=int(room.get("floor",1))
  if slice_mode and fl!=active_floor:continue
  var rect:Array=room.get("rect",[])
  if rect.size()!=4:continue
  var rx:=float(rect[0]);var rz:=float(rect[1]);var rw:=float(rect[2]);var rd:=float(rect[3])
  var y:=float(fl-1)*float(manifest.get("shell",{}).get("floor_height_m",3.6))
  var h:=abs(str(room.get("id","")).hash())
  # 吊灯：房间中心
  var lamp:Array=LIB.ceiling_lamp(h%61,0.25)
  for pt in lamp:
   var pc:Vector3=pt.center
   _box(Vector3(rx+rw*0.5+pc.x,y+3.4+pc.y,rz+rd*0.5+pc.z),pt.size,_family_key(str(pt.get("family","metal"))))
  # 门框：在门的墙位置
  for d in room.get("doors",[]):
   var c:Array=d.get("center",[])
   if c.size()!=2:continue
   var dx:=float(c[0]);var dz:=float(c[1])
   var df:Array=LIB.door_frame(1.0,2.1,0.12,h%53,0.45)
   for pt in df:
    var pc2:Vector3=pt.center
    _box(Vector3(dx+pc2.x,y+pc2.y,dz+pc2.z),pt.size,_family_key(str(pt.get("family","painted"))))

'''
anchor = "func _draw_obstacle(obstacle:Dictionary) -> void:"
if anchor in src:
    src = src.replace(anchor, fn + anchor, 1)
    print("functions added")
else:
    print("B NOT FOUND")

# 3) _rebuild 里调用 fixtures
old3 = ''' # 生活杂物：按房间类型摆放，作为资源点的视觉载体
 _draw_clutter()'''
new3 = ''' # 生活杂物与建筑构件
 _draw_fixtures()
 _draw_clutter()'''
if old3 in src:
    src = src.replace(old3, new3, 1)
    print("fixtures call added")
else:
    print("C NOT FOUND")

p.write_text(src, encoding="utf-8")
print("done")
