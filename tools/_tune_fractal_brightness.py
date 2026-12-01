import pathlib

# 数值反馈：B 与 F 的平均亮度 0.44 / 0.42 太高，在深色界面里会"发白"。
# 目标区间 0.10–0.30（和 A/C/E 一致）。降低整体亮度并加强暗角。

p = pathlib.Path(r"D:\shift-pixel\prototype\shaders\fractal_styles\b_lattice.gdshader")
s = p.read_text(encoding="utf-8")
s = s.replace("	layer_col = mix(tint_deep.rgb * 1.6, layer_col, smoothstep(0.05, 0.45, level));",
              "	layer_col = mix(tint_deep.rgb * 1.05, layer_col * 0.62, smoothstep(0.05, 0.45, level));")
s = s.replace("	col += tint_hot.rgb * edge * visible * (0.35 + 0.5 * energy) * bevel;",
              "	col += tint_hot.rgb * edge * visible * (0.24 + 0.34 * energy) * bevel;")
s = s.replace("	col += tint_hot.rgb * spark * (0.4 + 0.7 * energy);",
              "	col += tint_hot.rgb * spark * (0.34 + 0.55 * energy);")
s = s.replace("	col *= 1.0 - 0.45 * smoothstep(0.55, 1.4, length(p));",
              "	col *= 1.0 - 0.62 * smoothstep(0.42, 1.32, length(p));")
p.write_text(s, encoding="utf-8")
print("b_lattice darkened")

p2 = pathlib.Path(r"D:\shift-pixel\prototype\shaders\fractal_styles\f_mirror_hall.gdshader")
s2 = p2.read_text(encoding="utf-8")
s2 = s2.replace("	col += tint_core.rgb * hole * 0.045 * (1.0 - depth);",
                "	col += tint_core.rgb * hole * 0.028 * (1.0 - depth);")
s2 = s2.replace("	col += frame_col * (1.0 - depth * 0.55) * (0.55 + 0.45 * energy) * bevel;",
                "	col += frame_col * (1.0 - depth * 0.62) * (0.32 + 0.30 * energy) * bevel;")
s2 = s2.replace("	col += frame_col * glow * 0.16 * bevel;",
                "	col += frame_col * glow * 0.09 * bevel;")
s2 = s2.replace("	col += tint_hot.rgb * lamp * frame * (0.85 + 0.5 * energy);",
                "	col += tint_hot.rgb * lamp * frame * (0.60 + 0.40 * energy);")
s2 = s2.replace("	col *= 1.0 - 0.50 * smoothstep(0.55, 1.45, length(p));",
                "	col *= 1.0 - 0.66 * smoothstep(0.40, 1.30, length(p));")
p2.write_text(s2, encoding="utf-8")
print("f_mirror_hall darkened")