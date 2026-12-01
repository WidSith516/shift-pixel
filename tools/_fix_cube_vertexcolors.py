import pathlib

# 诊断：3D 渲染里出现纯白 —— 说明 MultiMesh 的实例色没进来。
# 但注意 psygraph_3d_view 的 _make_cube_instance 是有 set_instance_color 的。
# 更可能的问题：GEO.create(bevel) 返回的 ArrayMesh 没有顶点色属性，
# 而 MultiMesh.use_colors 要求网格本身带 COLOR 层，否则实例色被忽略。
# 修法：不用顶点色属性，改用 Instance Shader 的 INSTANCE_CUSTOM（set_instance_color
# 实际写入的是 instance color，在 spatial shader 里对应 COLOR * use_colors）。
# 最稳的做法：给网格加 COLOR 顶点属性（全白），再靠 instance color 相乘。

p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_graph_3d_view.gd")
s = p.read_text(encoding="utf-8")

# 1) 网格：用 SurfaceTool 重建一份自带白色顶点色的网格
old = '''const LINK_CUBE := 0.032'''
new = '''## 生成一个带白色顶点色属性的立方体网格。
## MultiMesh.use_colors 只有在网格自身有 COLOR 顶点层时才会把实例色传进
## spatial shader 的 COLOR；共享的 voxel_geometry 网格没有这一层，所以颜色全丢。
func _make_cube_mesh(bevel: float) -> ArrayMesh:
	var base: ArrayMesh = GEO.create(bevel)
	var st := SurfaceTool.new()
	st.create_from(base, 0)
	var arrays: Array = st.commit_to_arrays()
	if arrays.size() > 0:
		var vcount: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var colors := PackedColorArray()
		colors.resize(vcount)
		for i in range(vcount):
			colors[i] = Color(1, 1, 1, 1)
		arrays[Mesh.ARRAY_COLOR] = colors
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out

const LINK_CUBE := 0.032'''
assert old in s
s = s.replace(old, new, 1)

# 2) 两处 mesh 赋值都改用带顶点色的
s = s.replace("	mm.mesh = GEO.create(CUBE_BEVEL)\n	mm.instance_count = maxi(1, points.size())",
              "	mm.mesh = _make_cube_mesh(CUBE_BEVEL)\n	mm.instance_count = maxi(1, points.size())")
s = s.replace("	mm.mesh = GEO.create(CUBE_BEVEL)\n	mm.instance_count = 1",
              "	mm.mesh = _make_cube_mesh(CUBE_BEVEL)\n	mm.instance_count = 1")

p.write_text(s, encoding="utf-8")
print("cube mesh now carries white vertex colors")
print("mesh assignments:", s.count("_make_cube_mesh(CUBE_BEVEL)"))