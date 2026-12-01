extends SceneTree
## 快速验证：Godot 4.7 是否支持 shader 里的定长数组 uniform，以及怎么传。

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform vec4 nodes[8];
uniform vec4 links[8];
uniform int node_count = 0;
void fragment() {
	vec4 acc = vec4(0.0);
	for (int i = 0; i < 8; i++) {
		if (i >= node_count) break;
		acc += nodes[i] * 0.01 + links[i] * 0.01;
	}
	COLOR = vec4(acc.rgb, 1.0);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var ok_nodes := true
	var ok_links := true
	# 方式 A: 普通 Array of Vector4
	mat.set_shader_parameter("nodes", [Vector4(1, 2, 3, 4), Vector4(5, 6, 7, 8)])
	# 方式 B: PackedVector4Array
	mat.set_shader_parameter("links", PackedVector4Array([Vector4(1, 0, 0, 0)]))
	mat.set_shader_parameter("node_count", 2)
	var g = mat.get_shader_parameter("nodes")
	var h = mat.get_shader_parameter("links")
	print("nodes param -> ", g, " links -> ", h)
	print("supports_array_uniform: ", g != null and h != null)
	ok_nodes = g != null
	ok_links = h != null
	print("RESULT supports=", ok_nodes and ok_links)
	quit(0)