import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_graph_3d_view.gd")
s = p.read_text(encoding="utf-8")

# look_at 在节点还没进树时不可用 —— 相机必须在 _ready 之后才能 look_at。
# 改成先记录目标，进树后用 look_at_from_position 或延迟一帧。
old = '''	camera = Camera3D.new()
	camera.fov = 42.0
	camera.position = Vector3(1.85, 1.42, 2.55)
	camera.look_at(Vector3(0.0, 0.12, 0.0), Vector3.UP)
	camera.near = 0.05
	camera.far = 40.0
	add_child(camera)
	camera.current = true'''
new = '''	camera = Camera3D.new()
	camera.fov = 42.0
	camera.position = Vector3(1.85, 1.42, 2.55)
	camera.near = 0.05
	camera.far = 40.0
	add_child(camera)
	camera.current = true
	# 必须等节点进树后才能 look_at；否则 Godot 4 报 "Node not inside tree"。
	camera.look_at_from_position(camera.position, Vector3(0.0, 0.12, 0.0), Vector3.UP)'''
assert old in s
s = s.replace(old, new, 1)

# _frame_camera 同理
old2 = '''	camera.position = center + Vector3(dist * 0.55, dist * 0.55, dist * 0.80)
	camera.look_at(center, Vector3.UP)'''
new2 = '''	camera.position = center + Vector3(dist * 0.55, dist * 0.55, dist * 0.80)
	if camera.is_inside_tree():
		camera.look_at(center, Vector3.UP)
	else:
		camera.look_at_from_position(camera.position, center, Vector3.UP)'''
assert old2 in s
s = s.replace(old2, new2, 1)

p.write_text(s, encoding="utf-8")
print("camera look_at fixed for tree state")