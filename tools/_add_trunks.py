import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\shaders\psyche_nucleus.gdshader")
s = p.read_text(encoding="utf-8")

# 结构感不够：细枝再多也读不出"四个区"。
# 加四根粗主干（每区一根），从核直通到 0.92，宽度 0.042。
old = "	// ── 合成：底 + 核 + 枝 + 流光 ─────────────────────────────────"
new = '''	// ── 主干：每区一根粗干线，让"四个激活区"一眼可数 ───────────────
	float trunk = 0.0;
	for (int s2 = 0; s2 < 4; s2++) {
		float tb = float(s2) * TAU_CONST / 4.0 + TAU_CONST / 8.0 + sd * 0.7;
		float sact2 = 0.0;
		if (s2 == 0) sact2 = region.r;
		else if (s2 == 1) sact2 = region.g;
		else if (s2 == 2) sact2 = region.b;
		else sact2 = region.a;
		sact2 = clamp(sact2, 0.10, 1.0);
		float g2 = clamp(growth * 1.45 - float(s2) * 0.10, 0.0, 1.0);
		float tl, tp;
		ray(p, tb, tl, tp);
		float tw = 0.044 + 0.020 * sact2;
		float tk = stroke(tl, tp, mix(0.20, 0.94, g2) * mix(0.55, 1.0, sact2), tw, 0.42);
		trunk = max(trunk, tk * mix(0.45, 1.0, sact2));
	}

	// ── 合成：底 + 核 + 枝 + 流光 ─────────────────────────────────'''
assert old in s
s = s.replace(old, new, 1)

# 主干画在枝之前（枝压在主干上，视觉上"分出细枝"）
old2 = "	// 枝（3 级带）"
new2 = '''	// 主干（粗，先铺底）
	col = mix(col, mid * 1.15 + hot * 0.12, trunk * 0.95);
	col += hot * pow(trunk, 1.6) * 0.55;

	// 枝（3 级带）'''
assert old2 in s
s = s.replace(old2, new2, 1)

p.write_text(s, encoding="utf-8")
print("sector trunks added")