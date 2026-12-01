import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\avatar_render_probe.gd")
s = p.read_text(encoding="utf-8")

# 边缘占比要相对"人物占屏比例"看，否则取景一变阈值就失效。
# 换成"细节密度 = 边缘像素 / 人物像素"，与构图无关。
old = '''	check(float(m["edge_ratio"]) > 0.02, "has_detail:%.3f" % float(m["edge_ratio"]))'''
new = '''	var detail_density := float(m["edge_ratio"]) / maxf(float(m["coverage"]), 0.01)
	check(detail_density > 0.08, "has_detail:%.3f (edge/coverage)" % detail_density)'''
assert old in s
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8")
print("detail metric normalized by coverage")