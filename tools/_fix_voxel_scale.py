import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\voxel_rig.gd")
s = p.read_text(encoding="utf-8")

# 致命 bug：模板网格是 1 米立方体，实例变换却用 Basis.IDENTITY，
# 于是每个体素都是 1 米大，几百个互相穿插 → 画面完全糊成一团（"没正常渲染"）。
# 必须按格子尺寸缩放到 cell * 0.96，和 voxel_body.emit 的约定保持一致。
old = '''	var origin := centroid * cell + Vector3.ONE * cell * 0.5 - shift
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_colors = true
	mesh.mesh = FACE.create(BEVEL_W)
	mesh.instance_count = cells.size()
	var i := 0
	var ordered := cells.keys()
	ordered.sort()
	for k in ordered:
		var pos: Vector3 = Vector3(k) * cell + Vector3.ONE * cell * 0.5 - origin - shift
		var xf := Transform3D(Basis.IDENTITY, pos)
		mesh.set_instance_transform(i, xf)
		mesh.set_instance_color(i, cells[k])
		i += 1'''
new = '''	var origin := centroid * cell + Vector3.ONE * cell * 0.5 - shift
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_colors = true
	mesh.mesh = FACE.create(BEVEL_W)
	mesh.instance_count = cells.size()
	# 模板是 1m 立方体：实例必须缩到格子大小，否则每个体素都是 1 米，
	# 几百个叠在一起就是一团糊——这是"体素完全没正常渲染"的直接原因。
	var side := cell * 0.96
	var basis := Basis.IDENTITY.scaled(Vector3(side, side, side))
	var i := 0
	var ordered := cells.keys()
	ordered.sort()
	for k in ordered:
		var pos: Vector3 = Vector3(k) * cell + Vector3.ONE * cell * 0.5 - origin - shift
		mesh.set_instance_transform(i, Transform3D(basis, pos))
		mesh.set_instance_color(i, cells[k])
		i += 1'''
assert old in s
s = s.replace(old, new, 1)

p.write_text(s, encoding="utf-8")
print("rig: instances now scaled to cell size")

# 探针补一条：实例缩放必须等于格子尺寸（防止再退回 1 米立方体）
p2 = pathlib.Path(r"D:\shift-pixel\prototype\tests\rig_probe.gd")
s2 = p2.read_text(encoding="utf-8")
old2 = '''	# 父子关系正确'''
new2 = '''	# 体素实例必须缩放到格子尺寸：模板是 1m 立方体，漏了缩放就会一团糊
	var first_chunk: Node3D = rig.chunks.values()[0]
	var mmi: MultiMeshInstance3D = null
	for c in first_chunk.get_children():
		if c is MultiMeshInstance3D:
			mmi = c
			break
	check(mmi != null, "chunk_has_multimesh")
	if mmi != null and mmi.multimesh != null and mmi.multimesh.instance_count > 0:
		var xf: Transform3D = mmi.multimesh.get_instance_transform(0)
		var sc: float = xf.basis.get_scale().x
		var want := float(rig.last_bone_stats.get("cell", 0.035)) * 0.96
		check(absf(sc - want) < 0.0005, "voxel_scaled_to_cell:%.4f want %.4f" % [sc, want])
		check(sc < 0.2, "voxel_not_meter_cube:%.3f" % sc)

	# 父子关系正确'''
assert old2 in s2
s2 = s2.replace(old2, new2, 1)
p2.write_text(s2, encoding="utf-8")
print("rig_probe: scale assertion added")