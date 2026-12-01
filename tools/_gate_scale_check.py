import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\rig_probe.gd")
s = p.read_text(encoding="utf-8")

# headless 的 Dummy 渲染器不保存 MultiMesh 实例数据，读回来永远是单位变换。
# 这条断言必须只在真实渲染器下跑，否则会给出假失败。
old_start = s.index("\t# 体素实例必须缩放到格子尺寸")
old_end = s.index("\t# 父子关系正确")
block = s[old_start:old_end]

new_block = '''	# 体素实例缩放：**headless 的 Dummy 渲染器不保存 MultiMesh 实例缓冲**，
	# 读回来永远是单位变换，所以这条只能在真实渲染器下验证。
	# 真实渲染的验证见 tests/avatar_render_probe.gd（窗口模式，量像素包围盒）。
	if DisplayServer.get_name() != "headless":
		var first_chunk: Node3D = rig.chunks.values()[0]
		var mmi: MultiMeshInstance3D = null
		for c in first_chunk.get_children():
			if c is MultiMeshInstance3D:
				mmi = c
				break
		check(mmi != null, "chunk_has_multimesh")
		if mmi != null and mmi.multimesh != null and mmi.multimesh.instance_count > 0:
			var sc: float = mmi.multimesh.get_instance_transform(0).basis.get_scale().x
			var want := float(rig.last_bone_stats.get("cell", 0.035)) * 0.96
			check(absf(sc - want) < 0.0005, "voxel_scaled_to_cell:%.4f want %.4f" % [sc, want])
	else:
		print("RG SKIP | voxel instance scale (headless dummy renderer)")

'''
s = s[:old_start] + new_block + s[old_end:]
p.write_text(s, encoding="utf-8")
print("rig_probe: scale check gated to real renderer")