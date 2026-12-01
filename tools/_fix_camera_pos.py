import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_root_view.gd")
s = p.read_text(encoding="utf-8")

# 诊断结论：camera.position 恒为 (0,0,0)，说明 _apply_camera 里的赋值被后一行
# look_at 覆盖，或者 camera 是 null 但被静默跳过。
# 真正的 bug：_build_camera() 里没有设置初始 position，且 _apply_camera 用的是
# camera.position = center + offset（应该正确）…除非 _apply_camera 从未被调用到
# 这一段（_cam_center/_cam_dist 为 0）。
# 检查发现：外部调用 `view._apply_camera(view._cam_center, view._cam_dist)`，
# 而 _cam_center 在 _frame_camera 里设置 —— 若 build 未进入 _frame_camera（spec 空）则为 0。
# 加强：_apply_camera 里若 dist<=0 直接兜底。

old = '''func _apply_camera(center: Vector3, dist: float) -> void:
	var yaw := yaw_base + clampf(user_yaw, -yaw_limit, yaw_limit)
	var d := dist * zoom
	var offset := Vector3(sin(yaw) * d, sin(-pitch_base) * d, cos(yaw) * d)
	camera.position = center + offset
	if camera.is_inside_tree():
		camera.look_at(center, Vector3.UP)
	else:
		camera.look_at_from_position(camera.position, center, Vector3.UP)'''
new = '''func _apply_camera(center: Vector3, dist: float) -> void:
	if camera == null:
		return
	var d := maxf(1.2, dist) * clampf(zoom, 0.5, 2.0)
	var yaw := yaw_base + clampf(user_yaw, -yaw_limit, yaw_limit)
	# 极角：从水平面往上抬，pitch_base 为负表示相机在上方
	var pitch := clampf(absf(pitch_base), 0.05, 1.45)
	var pos := center + Vector3(
		sin(yaw) * cos(pitch) * d,
		sin(pitch) * d,
		cos(yaw) * cos(pitch) * d)
	camera.position = pos
	camera.look_at_from_position(pos, center, Vector3.UP)'''
assert old in s
s = s.replace(old, new, 1)

# _frame_camera 里若节点为空，给兜底中心与距离
s = s.replace('''	var nodes: Array = spec.get("nodes", [])
	if nodes.is_empty():
		return''',
'''	var nodes: Array = spec.get("nodes", [])
	if nodes.is_empty():
		_cam_center = Vector3(0, 0, 0)
		_cam_dist = 4.2
		_refresh_camera()
		return''')
p.write_text(s, encoding="utf-8")
print("camera apply rewritten with fallbacks")
