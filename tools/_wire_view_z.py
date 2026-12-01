import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_fractal_view.gd")
s = p.read_text(encoding="utf-8")

# apply_graph：把 sx/sy/z/depth 一并传给 shader，并新增 node_depth
old = '''	var nd: Array = []
	var nl: Array = []
	var nm: Array = []'''
new = '''	var nd: Array = []
	var ndep: Array = []
	var nl: Array = []
	var nm: Array = []'''
assert old in s
s = s.replace(old, new, 1)

old2 = '''	for i in range(20):
		if i < nodes.size():
			var n2: Dictionary = nodes[i]
			nd.append(Vector4(float(n2.get("x", 0.5)), float(n2.get("y", 0.5)),
				float(int(n2.get("dim", 0))), float(n2.get("r", 0.02))))
		else:
			nd.append(Vector4(0.5, 0.5, 0.0, 0.0))'''
new2 = '''	for i in range(20):
		if i < nodes.size():
			var n2: Dictionary = nodes[i]
			# 用投影后的屏幕坐标 sx/sy；没有就退回 x/y
			var sx: float = float(n2.get("sx", n2.get("x", 0.5)))
			var sy: float = float(n2.get("sy", n2.get("y", 0.5)))
			nd.append(Vector4(sx, sy, float(int(n2.get("dim", 0))), float(n2.get("r", 0.02))))
			ndep.append(Vector4(float(n2.get("z", 0.0)), float(n2.get("depth", 0.0)),
				float(_kind_id(str(n2.get("kind", "")))), 0.0))
		else:
			nd.append(Vector4(0.5, 0.5, 0.0, 0.0))
			ndep.append(Vector4(0.0, 1.0, 0.0, 0.0))'''
assert old2 in s
s = s.replace(old2, new2, 1)

# 链路端点也用投影坐标
old3 = '''			var a: Dictionary = by_id.get(str(l.get("a", "")), {})
			var b: Dictionary = by_id.get(str(l.get("b", "")), {})
			nl.append(Vector4(float(a.get("x", 0.5)), float(a.get("y", 0.5)),
				float(b.get("x", 0.5)), float(b.get("y", 0.5))))'''
new3 = '''			var a: Dictionary = by_id.get(str(l.get("a", "")), {})
			var b: Dictionary = by_id.get(str(l.get("b", "")), {})
			nl.append(Vector4(
				float(a.get("sx", a.get("x", 0.5))), float(a.get("sy", a.get("y", 0.5))),
				float(b.get("sx", b.get("x", 0.5))), float(b.get("sy", b.get("y", 0.5)))))'''
assert old3 in s
s = s.replace(old3, new3, 1)

# 推 node_depth
s = s.replace('''	shader_material.set_shader_parameter("node_data", nd)''',
'''	shader_material.set_shader_parameter("node_data", nd)
	shader_material.set_shader_parameter("node_depth", ndep)''')

# 补 _kind_id 与 flow_gain 参数
if "func _kind_id" not in s:
    s = s.rstrip() + '''


func _kind_id(kind: String) -> int:
	match kind:
		"core": return 0
		"hub": return 1
		"evidence": return 2
		"defense": return 3
		"relation": return 4
		_: return 5
'''
p.write_text(s, encoding="utf-8")
print("view: sx/sy + node_depth wired")