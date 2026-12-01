import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\voxel_rig.gd")
s = p.read_text(encoding="utf-8")

# voxel_geometry 只有 create(bevel)，没有 build_template；统一用它
s = s.replace("	mesh.mesh = FACE.build_template(BEVEL_W, BEVEL_D)",
              "	mesh.mesh = FACE.create(BEVEL_W)")

# 材质：默认给 null 让 MultiMesh 用顶点色 + 引擎默认；这里不新建 ShaderMaterial
s = s.replace('''func _default_materials() -> Dictionary:
	var mat := ShaderMaterial.new()
	return {"voxel": mat}''',
              '''func _default_materials() -> Dictionary:
	# 顶点色已经在多网格里，材质留空即用引擎默认；
	# 调用方可以传自己的材质表覆盖。
	return {}''')

p.write_text(s, encoding="utf-8")
print("rig helpers aligned with actual APIs")