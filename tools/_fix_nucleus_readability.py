import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\shaders\psyche_nucleus.gdshader")
s = p.read_text(encoding="utf-8")

# 1) 线宽要跟分辨率走，否则 480×360 下只有 1–2% 亮部（等于看不见）
s = s.replace("	float t = TIME * flow_speed;",
              "	float t = TIME * flow_speed;\n"
              "	// 线宽随分辨率缩放：小窗口下同样粗细才读得出来\n"
              "	float px = res.y / 600.0;")
s = s.replace("			float w0 = 0.027 + 0.015 * sact;",
              "			float w0 = (0.027 + 0.015 * sact) * px;")
s = s.replace("		float tw = 0.044 + 0.020 * sact2;",
              "		float tw = (0.044 + 0.020 * sact2) * px;")
s = s.replace("		float tick = stroke(tal, tpe, 0.075, 0.0022, 0.2) * step(0.78, r) * step(r, 0.92);",
              "		float tick = stroke(tal, tpe, 0.075, 0.0022 * px, 0.2) * step(0.78, r) * step(r, 0.92);")
s = s.replace("		pin = max(pin, stroke(al, pe, 0.30, 0.0035, 0.4) * 0.55);",
              "		pin = max(pin, stroke(al, pe, 0.30, 0.0035 * px, 0.4) * 0.55);")
s = s.replace("	float core_r = 0.085 + 0.02 * arousal;",
              "	float core_r = 0.085 + 0.03 * arousal;")

# 2) 唤起要真的提亮：主干、核、流光都跟着
s = s.replace("		trunk = max(trunk, tk * mix(0.45, 1.0, sact2));",
              "		trunk = max(trunk, tk * mix(0.45, 1.0, sact2) * (0.75 + 0.55 * arousal));")
s = s.replace("	col += hot * core_ring * (0.55 + 0.45 * arousal);",
              "	col += hot * core_ring * (0.55 + 0.95 * arousal);")
s = s.replace("	col += hot * (1.0 - smoothstep(0.0, 0.20, r)) * 0.55;",
              "	col += hot * (1.0 - smoothstep(0.0, 0.20, r)) * (0.35 + 0.75 * arousal);")
s = s.replace("			flow = max(flow, st * pulse * (0.55 + 0.75 * arousal));",
              "			flow = max(flow, st * pulse * (0.35 + 1.35 * arousal));")

p.write_text(s, encoding="utf-8")
print("nucleus: resolution-relative strokes + arousal drives brightness")