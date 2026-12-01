import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\shaders\psyche_nucleus.gdshader")
s = p.read_text(encoding="utf-8")

# 实测亮部占比只有 2–3%，太暗，等于"看不清"。
# 目标：亮部 8–18%、平均亮度 0.08–0.15。
# 手段：枝更粗、分级更亮、底加一层极弱底盘、流光更强。
s = s.replace("			float w0 = 0.016 + 0.010 * sact;",
              "			float w0 = 0.027 + 0.015 * sact;")
s = s.replace("			float level = seg < 0.42 ? 0.55 : (seg < 0.76 ? 0.95 : 1.35);",
              "			float level = 0.78;\n			if (seg >= 0.42) level = 1.18;\n			if (seg >= 0.76) level = 1.58;")
s = s.replace("	vec3 col = col_base;\n\n	// 底：极弱的环境辉光，让\"有形体\"但不抢\n	col += mid * 0.035 * (1.0 - smoothstep(0.2, 1.0, r));",
              "	vec3 col = col_base;\n\n	// 底盘：一圈很淡的径向底，让枝的轮廓有着落（否则纯黑上细线读不出结构）\n"
              "	col += mid * 0.075 * (1.0 - smoothstep(0.10, 0.92, r));\n"
              "	col += col_deep * 0.16 * smoothstep(1.05, 0.55, r);\n\n"
              "	// 刻度：每 30° 一根短刻线，提供可数的参考系\n"
              "	for (int k2 = 0; k2 < 12; k2++) {\n"
              "		float ta = float(k2) * TAU_CONST / 12.0 + sd * 0.1;\n"
              "		float tal, tpe;\n"
              "		ray(p, ta, tal, tpe);\n"
              "		float tick = stroke(tal, tpe, 0.075, 0.0022, 0.2) * step(0.78, r) * step(r, 0.92);\n"
              "		col += mid * tick * 0.55;\n"
              "	}")
s = s.replace("	col = mix(col, mid * 1.15, core * 0.85);\n	col = mix(col, hot, core * 0.55);",
              "	col = mix(col, mid * 1.35, core * 0.92);\n	col = mix(col, hot, core * 0.72);")
s = s.replace("	col += hot * (1.0 - smoothstep(0.0, 0.16, r)) * 0.30;",
              "	col += hot * (1.0 - smoothstep(0.0, 0.20, r)) * 0.55;")
s = s.replace("	vec3 branch_col = mid * 0.9 + hot * 0.10;\n	col = mix(col, branch_col, clamp(ink, 0.0, 1.0) * 0.92);\n	col += hot * pow(clamp(ink - 0.9, 0.0, 1.0), 1.5) * 1.2;",
              "	vec3 branch_col = mid * 1.05 + hot * 0.22;\n	col = mix(col, branch_col, clamp(ink, 0.0, 1.0) * 1.0);\n	col += hot * pow(clamp(ink - 0.85, 0.0, 1.5), 1.35) * 1.5;")
s = s.replace("	col += hot * flow * 1.35;\n	col += hot * pow(flow, 6.0) * 0.9;",
              "	col += hot * flow * 1.75;\n	col += hot * pow(flow, 5.0) * 1.3;")
s = s.replace("	col = mix(col, mix(col_deep, mid, 0.6), clamp(aux, 0.0, 1.0) * 0.85);",
              "	col = mix(col, mix(col_deep, mid, 0.8), clamp(aux, 0.0, 1.0) * 0.95);")
s = s.replace("	col *= 1.0 - 0.55 * smoothstep(0.55, 1.35, r);",
              "	col *= 1.0 - 0.45 * smoothstep(0.62, 1.40, r);")

p.write_text(s, encoding="utf-8")
print("nucleus shader brightened + backdrop + ticks")