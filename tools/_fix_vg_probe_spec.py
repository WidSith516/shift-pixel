import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\voxel_graph_probe.gd")
s = p.read_text(encoding="utf-8")

s = s.replace('const VIEW = preload("res://psyche_fractal_view.gd")',
              'const VIEW = preload("res://psyche_fractal_view.gd")\nconst SPEC = preload("res://psyche_graph_spec.gd")')

# 用规则系统造图，而不是旧的 nucleus profile
old = '''	# 四维都激活，便于测色相
	view.apply_profile({"nucleus": 0, "valence": 0.0, "arousal": 0.5,
		"region": [0.9, 0.85, 0.9, 0.85], "seed": 0.37})'''
new = '''	# 四维都激活，便于测色相（图由规则系统生成）
	view.depth_mix = 0.55
	view.apply_graph(SPEC.new().build(_demo_data()))'''
assert old in s
s = s.replace(old, new, 1)

# 其它 apply_profile 调用同样替换
for pat, newcall in [
    ('''	view.depth_mix = 0.0
	view.apply_profile({"nucleus": 0, "valence": 0.0, "arousal": 0.5,
		"region": [0.9, 0.85, 0.9, 0.85], "seed": 0.37})''',
     '''	view.depth_mix = 0.0
	view.apply_graph(SPEC.new().build(_demo_data()))'''),
    ('''	view.depth_mix = 0.55
	view.apply_profile({"nucleus": 0, "valence": 0.0, "arousal": 0.5,
		"region": [0.9, 0.85, 0.9, 0.85], "seed": 0.37})''',
     '''	view.depth_mix = 0.55
	view.apply_graph(SPEC.new().build(_demo_data()))'''),
    ('''	view.apply_profile({"nucleus": 2, "valence": -0.5, "arousal": 0.05,
		"region": [0.5, 0.5, 0.9, 0.4], "seed": 0.4})''',
     '''	view.apply_graph(SPEC.new().build(_demo_data()))'''),
    ('''	view.apply_profile({"nucleus": 2, "valence": -0.5, "arousal": 0.95,
		"region": [0.5, 0.5, 0.9, 0.4], "seed": 0.4})''',
     '''	view.apply_graph(SPEC.new().build(_demo_data()))'''),
]:
    s = s.replace(pat, newcall, 1)

# 补 _demo_data
if "func _demo_data" not in s:
    s = s.rstrip() + '''


## 四维都强的样例：用于测"四色相 + 链路 + 体素"
func _demo_data() -> Dictionary:
	var ev: Array = []
	for i in range(10):
		ev.append({"id": "ev_%d" % i, "dim": i % 4, "weight": 0.7,
			"age": float(i) / 10.0})
	var defs: Array = []
	for i in range(3):
		defs.append({"id": "d_%d" % i, "dim": i, "intensity": 0.8})
	var rels: Array = []
	for i in range(3):
		rels.append({"id": "r_%d" % i, "dim_a": i, "dim_b": (i + 1) % 4, "weight": 0.7})
	return {"dimensions": [0.9, 0.85, 0.9, 0.85], "evidence": ev, "defenses": defs, "relations": rels}
'''
p.write_text(s, encoding="utf-8")
print("probe uses rule-based graph")