import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\voxel_rig.gd")
s = p.read_text(encoding="utf-8")

# MultiMesh 的 use_colors 只有在材质把顶点色当 albedo 时才可见。
# 之前 material_override 传 null，结果所有体素都渲染成默认白灰 —— 颜色全丢。
old = '''func _default_materials() -> Dictionary:
	# 顶点色已经在多网格里，材质留空即用引擎默认；
	# 调用方可以传自己的材质表覆盖。
	return {}'''
new = '''## 每个体素用实例色着色。BaseMaterial3D 打开 vertex_color_use_as_albedo 即可，
## 不需要写 shader（和建筑那套 ShaderMaterial 也就解耦了）。
func _default_materials() -> Dictionary:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.86
	mat.metallic = 0.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	return {"voxel": mat}'''
assert old in s
s = s.replace(old, new, 1)

# 没拿到材质时也要给默认材质，不能留 null
old2 = '''	mm.material_override = material_table.get("voxel", null)'''
new2 = '''	mm.material_override = material_table.get("voxel", null)
	if mm.material_override == null:
		mm.material_override = _default_materials()["voxel"]'''
assert old2 in s
s = s.replace(old2, new2, 1)

p.write_text(s, encoding="utf-8")
print("rig: vertex-color material applied")

# 预览视口多等几帧
p2 = pathlib.Path(r"D:\shift-pixel\prototype\tests\entry_capture.gd")
s2 = p2.read_text(encoding="utf-8")
s2 = s2.replace('''	for i in range(8):
		await process_frame
	_emit("preview_viewport", _grab_viewport(creator))''',
'''	for i in range(18):
		await process_frame
	_emit("preview_viewport", _grab_viewport(creator))''')
p2.write_text(s2, encoding="utf-8")
print("entry_capture: viewport wait 18 frames")