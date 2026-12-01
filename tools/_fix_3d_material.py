import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_graph_3d_view.gd")
s = p.read_text(encoding="utf-8")

# 问题：整张图只有 34 色、单一色相族 —— 说明顶点色没被材质采样，
# 立方体全是一个米灰色。StandardMaterial3D 的 vertex_color_use_as_albedo
# 在 Compatibility 渲染器下必须同时给 albedo_color=白 才不会被相乘成灰。
old = '''func _cube_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.78
	m.metallic = 0.04
	m.specular = 0.28
	return m'''
new = '''func _cube_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	# Compatibility 渲染器下：albedo_color 会与顶点色相乘。
	# 若 albedo 不是纯白，四维色会被压成同一个灰——这正是之前"只有 34 色"的原因。
	m.albedo_color = Color(1, 1, 1, 1)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.72
	m.metallic = 0.0
	# 关掉镜面高光，避免小立方体出现单点过曝
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	# 立方体很小，用轻微自发光把暗面托起来，否则环境光下几面全黑
	m.emission_enabled = true
	m.emission = Color(0.06, 0.07, 0.07)
	return m'''
assert old in s
s = s.replace(old, new, 1)

# 立方体尺寸整体放大一点（原 0.026 的链路块在 640px 视口里太小）
s = s.replace("const LINK_CUBE := 0.026", "const LINK_CUBE := 0.032")
s = s.replace("const LINK_STEP := 0.040", "const LINK_STEP := 0.046")

p.write_text(s, encoding="utf-8")
print("3D material fixed: albedo white + vertex color + no specular")