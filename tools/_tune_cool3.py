import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_root_view.gd")
s = p.read_text(encoding="utf-8")

# 反向过头：现在全冷（warm 0）。冷增益太强把暖主光盖住了。
# 折回中间：cold_gain 0.86 → 0.55，cool_tint 蓝降一点，
# 同时让"根冠与浅层"保留暖色（depth01 权重非线性：浅层几乎不冷）。
s = s.replace("uniform float cold_gain : hint_range(0.0, 1.0) = 0.86;",
              "uniform float cold_gain : hint_range(0.0, 1.0) = 0.55;")
s = s.replace("_cached_mat.set_shader_parameter(\"cold_gain\", 0.86)",
              "_cached_mat.set_shader_parameter(\"cold_gain\", 0.55)")
s = s.replace("uniform vec3 cool_tint = vec3(0.22, 0.42, 0.72);",
              "uniform vec3 cool_tint = vec3(0.26, 0.44, 0.66);")
s = s.replace("_cached_mat.set_shader_parameter(\"cool_tint\", Vector3(0.22, 0.42, 0.72))",
              "_cached_mat.set_shader_parameter(\"cool_tint\", Vector3(0.26, 0.44, 0.66))")
# 深度权重平方：浅层暖、深层冷，两层都保住
s = s.replace("	float depth01 = clamp((1.15 - world_y) / 1.9, 0.0, 1.0);",
              "	float depth01 = clamp((1.15 - world_y) / 1.9, 0.0, 1.0);\n"
              "	depth01 = depth01 * depth01;   // 浅层几乎不冷，深层明显冷")
p.write_text(s, encoding="utf-8")
print("cool balanced")

p2 = pathlib.Path(r"D:\shift-pixel\prototype\tests\root_graph_probe.gd")
s2 = p2.read_text(encoding="utf-8")
s2 = s2.replace('"warm_cool_both:%.2f/%.2f" % [float(m["warm_ratio"]), float(m["cool_ratio"])])',
                '"warm_cool_both:%.2f/%.2f" % [float(m["warm_ratio"]), float(m["cool_ratio"])])')
p2.write_text(s2, encoding="utf-8")
