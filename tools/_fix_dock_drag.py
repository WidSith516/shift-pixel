import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\data_dock.gd")
s = p.read_text(encoding="utf-8")

# 房间行：拖放用闭包捕获 room_id，比全局 hover 变量可靠
old = '''	room_rows.clear()
	for r in rooms:
		var row := Button.new()
		row.flat = true
		row.custom_minimum_size.y = 24
		row.add_theme_font_size_override("font_size", 12)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.size_flags_horizontal = SIZE_EXPAND_FILL
		row.text = str(r.get("name", ""))
		row.set_meta("room_id", str(r.get("id", "")))
		row.set_drag_forwarding(_room_drag, _can_drop_resident, _drop_resident)
		row.mouse_default_cursor_shape = Control.CURSOR_RAISE
		list.add_child(row)
		room_rows.append({"id": str(r.get("id", "")), "button": row,
			"count_label": Label.new()})'''
new = '''	room_rows.clear()
	for r in rooms:
		var rid := str(r.get("id", ""))
		var rname := str(r.get("name", ""))
		var row := Button.new()
		row.flat = true
		row.custom_minimum_size.y = 24
		row.add_theme_font_size_override("font_size", 12)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.size_flags_horizontal = SIZE_EXPAND_FILL
		row.text = rname
		row.set_meta("room_id", rid)
		row.set_meta("room_name", rname)
		row.set_drag_forwarding(
			func(_p): return null,
			func(_p, d): return d is Dictionary and str((d as Dictionary).get("type", "")) == "resident",
			func(_p, d):
				if d is Dictionary and str((d as Dictionary).get("type", "")) == "resident":
					assign_requested.emit(str((d as Dictionary).get("id", "")), rid))
		row.mouse_default_cursor_shape = Control.CURSOR_RAISE
		list.add_child(row)
		room_rows.append({"id": rid, "name": rname, "button": row})'''
assert old in s
s = s.replace(old, new, 1)

# 删除不再需要的顶层拖放函数
old2 = '''func _room_drag(_pos: Vector2) -> Variant:
	return null


func _can_drop_resident(_pos: Vector2, data: Variant) -> bool:
	return data is Dictionary and str((data as Dictionary).get("type", "")) == "resident"


func _drop_resident(_pos: Vector2, data: Variant) -> void:
	if not (data is Dictionary):
		return
	var rd: Dictionary = data
	if str(rd.get("type", "")) != "resident":
		return
	var room_id := _last_hover_room
	if room_id == "":
		return
	assign_requested.emit(str(rd.get("id", "")), room_id)


var _last_hover_room: String = ""


'''
assert old2 in s
s = s.replace(old2, "", 1)

# 房间表刷新：保留房间名，不被重复拼接污染
old3 = '''	for entry in room_rows:
		var rid := str(entry["id"])
		var btn2: Button = entry["button"]
		var n: int = int(room_counts.get(rid, 0))
		btn2.text = "%-10s  %d 人  %s" % [btn2.text.split("  ")[0], n, "使用中" if n > 0 else "空闲"]'''
new3 = '''	for entry in room_rows:
		var rid: String = str(entry["id"])
		var rname: String = str(entry.get("name", ""))
		var btn2: Button = entry["button"]
		var n: int = int(room_counts.get(rid, 0))
		btn2.text = "%-10s  %d 人  %s" % [rname, n, "使用中" if n > 0 else "空闲"]'''
assert old3 in s
s = s.replace(old3, new3, 1)

p.write_text(s, encoding="utf-8")
print("data_dock: closures per room row")