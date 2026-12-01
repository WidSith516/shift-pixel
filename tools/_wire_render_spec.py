import pathlib

# 1) 注册 graph_spec_probe
p = pathlib.Path(r"D:\shift-pixel\tools\run_regression.ps1")
s = p.read_text(encoding="utf-8-sig")
old = "'voxel_graph_probe', 'guide_flow_probe'"
new = "'voxel_graph_probe', 'graph_spec_probe', 'guide_flow_probe'"
assert old in s
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8-sig")
print("graph_spec_probe registered")

# 2) 渲染脚本改用规则系统（voxel_graph_render 里 apply_profile → apply_graph）
p2 = pathlib.Path(r"D:\shift-pixel\prototype\tests\voxel_graph_render.gd")
s2 = p2.read_text(encoding="utf-8")
s2 = s2.replace('const VIEW = preload("res://psyche_fractal_view.gd")',
                'const VIEW = preload("res://psyche_fractal_view.gd")\nconst SPEC = preload("res://psyche_graph_spec.gd")')
s2 = s2.replace('''			view.depth_mix = 0.55
			view.apply_profile({
				"nucleus": int(d["i"]),
				"valence": 0.4 if st == "calm" else -0.6,
				"arousal": 0.25 if st == "calm" else 0.95,
				"region": reg,
				"seed": 0.31 + float(d["i"]) * 0.13,
			})''',
'''			view.depth_mix = 0.55
			var spec = SPEC.new()
			view.apply_graph(spec.build(_data_for_dom(int(d["i"]), reg, st)))''')
p2.write_text(s2, encoding="utf-8")
print("render script: uses rule system")

# 3) 补 _data_for_dom 辅助
s2 = p2.read_text(encoding="utf-8")
if "_data_for_dom" in s2 and "func _data_for_dom" not in s2:
    s2 = s2.rstrip() + '''


## 造一份"某维度主导"的图数据：同维证据最多、防御压在主导维上
func _data_for_dom(dom: int, region: Array, state: String) -> Dictionary:
	var ev: Array = []
	for i in range(7):
		var dim: int = dom if i < 5 else (i % 4)
		ev.append({"id": "ev_%d" % i, "dim": dim,
			"weight": 0.5 + 0.07 * float(i % 4),
			"age": float(i) / 7.0})
	var defs: Array = []
	for i in range(2 if state == "tense" else 1):
		defs.append({"id": "def_%d" % i, "dim": dom, "intensity": 0.85 if state == "tense" else 0.45})
	var rels: Array = []
	for i in range(2):
		rels.append({"id": "r_%d" % i, "dim_a": dom, "dim_b": (dom + 1 + i) % 4,
			"weight": 0.6})
	return {"dimensions": region, "evidence": ev, "defenses": defs, "relations": rels}
'''
    p2.write_text(s2, encoding="utf-8")
    print("helper appended")