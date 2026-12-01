import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\data_dock.gd")
s = p.read_text(encoding="utf-8")

# GDScript 不允许直接对函数调用结果切片（str(...)[:4]）。
# 先落变量再切片。
old = '''func _format_row(r: Dictionary) -> String:
	return "%-4s %-6s %-6s %-4s %3d%% %3d" % [
		str(r.get("name", ""))[:4],
		str(r.get("role_short", r.get("role", "")))[:6],
		str(r.get("room", ""))[:6],
		str(r.get("status", ""))[:4],
		int(r.get("fatigue", 0)),
		int(r.get("trust", 0)),
	]'''
new = '''func _format_row(r: Dictionary) -> String:
	var nm := str(r.get("name", ""))
	var role := str(r.get("role_short", r.get("role", "")))
	var room := str(r.get("room", ""))
	var st := str(r.get("status", ""))
	return "%-4s %-6s %-6s %-4s %3d%% %3d" % [
		nm.substr(0, 4),
		role.substr(0, 6),
		room.substr(0, 6),
		st.substr(0, 4),
		int(r.get("fatigue", 0)),
		int(r.get("trust", 0)),
	]'''
assert old in s
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8")
print("data_dock: slicing fixed")