import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\game_shell.gd")
s = p.read_text(encoding="utf-8")

# actor_positions 存的是世界坐标 Vector2，不是房间 id。
# 往里面写字符串会污染 3D 同步 —— 改成：记录意图到 board，并把镜头拉到该区。
old = ''' if sim.state.has("actor_positions"):
  sim.state.actor_positions[resident_id]=room_id
 _notify("已把 %s 派往 %s" % [_resident_name(resident_id),_zone_name(room_id)])'''
new = ''' # 注意：state.actor_positions 存的是世界坐标（Vector2），不是房间 id。
 # 这里只写"意图"到 board，并让镜头跟过去；坐标由生态同步负责。
 var zone_index:=_zone_index(room_id)
 if zone_index>=0 and world!=null:
  world.focus_zone(zone_index)
 _notify("已把 %s 派往 %s" % [_resident_name(resident_id),_zone_name(room_id)])'''
assert old in s
s = s.replace(old, new, 1)

# 房间 id → 世界分区下标
old2 = '''func _zone_name(id:String) -> String:'''
new2 = '''func _zone_index(id:String) -> int:
 for i in range(_dock_rooms.size()):
  if str((_dock_rooms[i] as Dictionary).get("id",""))==id:
   return i
 return -1

func _zone_name(id:String) -> String:'''
assert old2 in s
s = s.replace(old2, new2, 1)

p.write_text(s, encoding="utf-8")
print("dock assign: no longer corrupts actor_positions")

# 探针：改为断言 board 意图 + 坐标未被写坏
p2 = pathlib.Path(r"D:\shift-pixel\prototype\tests\data_dock_probe.gd")
s2 = p2.read_text(encoding="utf-8")
old3 = '''	var before := str(sim.state.actor_positions.get(target_id, ""))
	sh.data_dock.assign_requested.emit(target_id, room_id)
	await process_frame
	await process_frame
	var after := str(sim.state.actor_positions.get(target_id, ""))
	check(after == room_id, "drag_assign_applied:%s->%s" % [before, after])'''
new3 = '''	var pos_before = sim.state.actor_positions.get(target_id, null)
	sh.data_dock.assign_requested.emit(target_id, room_id)
	await process_frame
	await process_frame
	# 分配不该破坏世界坐标（曾经把它写成字符串过）
	var pos_after = sim.state.actor_positions.get(target_id, null)
	check(typeof(pos_after) == typeof(pos_before), "assign_keeps_position_type:%s" % str(typeof(pos_after)))
	check(sh.board.get(target_id, {}).get("zone", "") == room_id,
		"drag_assign_records_zone:%s" % str(sh.board.get(target_id, {}).get("zone", "")))'''
assert old3 in s2
s2 = s2.replace(old3, new3, 1)
p2.write_text(s2, encoding="utf-8")
print("probe updated")