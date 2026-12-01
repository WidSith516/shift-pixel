import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\voxel_avatar.gd")
s = p.read_text(encoding="utf-8")

old = '''## 给预览相机用的包围尺寸
func bounds() -> Vector3:
	var h := 0.0
	var w := 0.6
	for child in _parts_root.get_children():
		if child is MeshInstance3D and child.mesh is BoxMesh:
			var m: BoxMesh = child.mesh
			h = maxf(h, child.position.y + m.size.y * 0.5)
			w = maxf(w, absf(child.position.x) + m.size.x * 0.5)
	return Vector3(w, h, w)'''
new = '''## 给预览相机用的包围尺寸
## 体素模式下没有 BoxMesh 子节点，必须用栅格统计，否则预览相机会框到空处。
func bounds() -> Vector3:
	if detail == "voxel" and not last_stats.is_empty():
		var bw := maxf(float(last_stats.get("width_m", 0.6)), float(last_stats.get("depth_m", 0.6)))
		var bh := float(last_stats.get("height_m", 1.7))
		var b := last_stats.get("bounds", [])
		var base_y := 0.0
		if b is Array and (b as Array).size() >= 6:
			base_y = float(b[1])
		return Vector3(maxf(0.5, bw), maxf(1.2, base_y + bh), maxf(0.5, bw))
	var h := 0.0
	var w := 0.6
	for child in _parts_root.get_children():
		if child is MeshInstance3D and child.mesh is BoxMesh:
			var m: BoxMesh = child.mesh
			h = maxf(h, child.position.y + m.size.y * 0.5)
			w = maxf(w, absf(child.position.x) + m.size.x * 0.5)
	return Vector3(w, h, w)'''
assert old in s, "bounds block not found"
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8")
print("bounds() fixed for voxel mode")