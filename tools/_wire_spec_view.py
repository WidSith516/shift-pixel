import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_fractal_view.gd")
s = p.read_text(encoding="utf-8")

s = s.replace('const SHADER_PATH := "res://shaders/psyche_voxel_graph.gdshader"',
              'const SHADER_PATH := "res://shaders/psyche_graph_voxel.gdshader"\n'
              'const SPEC = preload("res://psyche_graph_spec.gd")')

# 追加：把规则系统算出的 spec 推给 shader
old = "## 把一份精神分析结果推到 shader。"
new = '''## 用规则系统算出图，再推给 shader。
## spec: {nodes:[{id,x,y,dim,r,w}], links:[{a,b,type,w,corner}], stats}
func apply_graph(spec: Dictionary) -> void:
	if shader_material == null:
		return
	var nodes: Array = spec.get("nodes", [])
	var links: Array = spec.get("links", [])
	var nd: Array = []
	var nl: Array = []
	var nm: Array = []

	var by_id: Dictionary = {}
	for n in nodes:
		by_id[str((n as Dictionary).get("id", ""))] = n
	for i in range(20):
		if i < nodes.size():
			var n2: Dictionary = nodes[i]
			nd.append(Vector4(float(n2.get("x", 0.5)), float(n2.get("y", 0.5)),
				float(int(n2.get("dim", 0))), float(n2.get("r", 0.02))))
		else:
			nd.append(Vector4(0.5, 0.5, 0.0, 0.0))
	for i in range(32):
		if i < links.size():
			var l: Dictionary = links[i]
			var a: Dictionary = by_id.get(str(l.get("a", "")), {})
			var b: Dictionary = by_id.get(str(l.get("b", "")), {})
			nl.append(Vector4(float(a.get("x", 0.5)), float(a.get("y", 0.5)),
				float(b.get("x", 0.5)), float(b.get("y", 0.5))))
			nm.append(Vector4(float(l.get("type", 0)), float(l.get("w", 0.4)),
				float(l.get("corner", 0.0)), 1.0))
		else:
			nl.append(Vector4(0.0, 0.0, 0.0, 0.0))
			nm.append(Vector4(0.0, 0.0, 0.0, 0.0))

	shader_material.set_shader_parameter("node_data", nd)
	shader_material.set_shader_parameter("link_data", nl)
	shader_material.set_shader_parameter("link_meta", nm)
	shader_material.set_shader_parameter("node_count", nodes.size())
	shader_material.set_shader_parameter("link_count", links.size())
	_push_colors()
	growth = 0.0
	_growth_target = 1.0
	shader_material.set_shader_parameter("growth", growth)
	last_spec_stats = spec.get("stats", {})

var last_spec_stats: Dictionary = {}

## 把一份精神分析结果推到 shader。'''
assert old in s
s = s.replace(old, new, 1)

p.write_text(s, encoding="utf-8")
print("view: apply_graph wired")