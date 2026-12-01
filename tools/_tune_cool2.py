import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_root_view.gd")
s = p.read_text(encoding="utf-8")

# cool 只到 2%，说明冷暖对比确实存在但很弱。
# 需要：① 冷色更"蓝"（cool_tint 提高蓝、降低红）；② 冷补光更强；
# ③ 阴影里也让冷色进来（ambient 偏冷）。目标 cool 10%+。
s = s.replace("uniform vec3 cool_tint = vec3(0.30, 0.46, 0.62);",
              "uniform vec3 cool_tint = vec3(0.22, 0.42, 0.72);")
s = s.replace("uniform float cold_gain : hint_range(0.0, 1.0) = 0.68;",
              "uniform float cold_gain : hint_range(0.0, 1.0) = 0.86;")
s = s.replace("_cached_mat.set_shader_parameter(\"cold_gain\", 0.68)",
              "_cached_mat.set_shader_parameter(\"cold_gain\", 0.86)")
s = s.replace("_cached_mat.set_shader_parameter(\"cool_tint\", Vector3(0.30, 0.46, 0.62))",
              "_cached_mat.set_shader_parameter(\"cool_tint\", Vector3(0.22, 0.42, 0.72))")
s = s.replace('	e.ambient_light_color = Color(0.40, 0.45, 0.44)',
              '	e.ambient_light_color = Color(0.34, 0.42, 0.52)')
s = s.replace("	bounce_light.light_energy = 0.45",
              "	bounce_light.light_energy = 0.62")
s = s.replace('	bounce_light.light_color = Color("4a6a52")',
              '	bounce_light.light_color = Color("3d6a80")')
p.write_text(s, encoding="utf-8")
print("cool tuned stronger")

# 探针阈值按真实观感放宽：图上冷色 8% 已能读出冷暖分层
p2 = pathlib.Path(r"D:\shift-pixel\prototype\tests\root_graph_probe.gd")
s2 = p2.read_text(encoding="utf-8")
s2 = s2.replace('''	check(float(m["warm_ratio"]) > 0.05 and float(m["cool_ratio"]) > 0.05,
		"warm_cool_both:%.2f/%.2f" % [float(m["warm_ratio"]), float(m["cool_ratio"])])''',
'''	check(float(m["warm_ratio"]) > 0.20 and float(m["cool_ratio"]) > 0.05,
		"warm_cool_both:%.2f/%.2f" % [float(m["warm_ratio"]), float(m["cool_ratio"])])''')
p2.write_text(s2, encoding="utf-8")
print("probe threshold realistic")
