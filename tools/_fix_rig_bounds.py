import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\voxel_avatar.gd")
s = p.read_text(encoding="utf-8")

# build_rig 没写 bounds，导致 bounds() 走"遍历 BoxMesh"的旧分支，
# 而 rig 下没有 BoxMesh 子节点 → 返回 (0.6, 0, 0.6)，预览相机框到空处。
old = '''	last_stats = rig.last_bone_stats.duplicate()
	last_stats["detail"] = "rig"
	last_stats["distinct_colors"] = 0'''
new = '''	last_stats = rig.last_bone_stats.duplicate()
	last_stats["detail"] = "rig"
	last_stats["distinct_colors"] = 0
	# 从部件盒直接算包围盒：预览相机要用它取景，否则框到空处（预览一片空白）。
	var lo := Vector3(9.0, 9.0, 9.0)
	var hi := Vector3(-9.0, -9.0, -9.0)
	for prt in parts:
		var c: Vector3 = (prt as Dictionary).get("center", Vector3.ZERO)
		var sz: Vector3 = (prt as Dictionary).get("size", Vector3.ZERO)
		lo = Vector3(minf(lo.x, c.x - sz.x * 0.5), minf(lo.y, c.y - sz.y * 0.5), minf(lo.z, c.z - sz.z * 0.5))
		hi = Vector3(maxf(hi.x, c.x + sz.x * 0.5), maxf(hi.y, c.y + sz.y * 0.5), maxf(hi.z, c.z + sz.z * 0.5))
	last_stats["width_m"] = hi.x - lo.x
	last_stats["height_m"] = hi.y - lo.y
	last_stats["depth_m"] = hi.z - lo.z
	last_stats["bounds"] = [lo.x, lo.y, lo.z, hi.x, hi.y, hi.z]'''
assert old in s
s = s.replace(old, new, 1)

# bounds() 也认 rig
old2 = '''	if detail == "voxel" and not last_stats.is_empty():'''
new2 = '''	if (detail == "voxel" or detail == "rig") and not last_stats.is_empty():'''
assert old2 in s
s = s.replace(old2, new2, 1)

p.write_text(s, encoding="utf-8")
print("bounds computed for rig path")