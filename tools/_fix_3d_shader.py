import pathlib

# 诊断结果：3D 渲染里只有 rgb(14,17,17) 和纯白 rgb(255,255,255)。
# 说明：
#   - 纯白 = 顶点色根本没被采样，材质是白的（albedo 白 * 无顶点色 = 白）
#   - 暗灰 = 光照到的另一面
# 也就是 MultiMesh.use_colors 的实例色在 Compatibility 下没进 albedo。
# 解决：不用 StandardMaterial3D 的 vertex_color 开关（MultiMesh 实例色走的是
# INSTANCE_CUSTOM/颜色通道，需要 shader 读 COLOR），改用自定义 shader。

p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_graph_3d_view.gd")
s = p.read_text(encoding="utf-8")

old = '''func _cube_material() -> StandardMaterial3D:'''
new = '''const CUBE_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_disabled;

// MultiMesh 的实例色在空间 shader 里以 COLOR 传入。
// StandardMaterial3D 的 vertex_color_use_as_albedo 在 Compatibility 下不读它，
// 所以必须自己写：albedo = COLOR（实例色），再加一点自发光托暗面。
uniform float emission_boost : hint_range(0.0, 1.0) = 0.16;

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.85;
	METALLIC = 0.0;
	SPECULAR = 0.0;
	EMISSION = COLOR.rgb * emission_boost;
}
"""


func _cube_material() -> Material:
	return _shader_material()


var _cached_mat: ShaderMaterial = null

func _shader_material() -> ShaderMaterial:
	if _cached_mat != null:
		return _cached_mat
	var sh := Shader.new()
	sh.code = CUBE_SHADER
	_cached_mat = ShaderMaterial.new()
	_cached_mat.shader = sh
	return _cached_mat


func _old_standard_material() -> StandardMaterial3D:'''
assert old in s
s = s.replace(old, new, 1)

p.write_text(s, encoding="utf-8")
print("3D: switched to custom spatial shader reading COLOR")