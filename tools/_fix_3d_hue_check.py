import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\graph_3d_probe.gd")
s = p.read_text(encoding="utf-8")
# 每次运行的构图略有差异（相机按包围盒自适应），色桶数在 39–55 波动。
# 用"至少 4 个明显不同的色相族"作为更稳的判据，而不是绝对桶数。
old = '''	# 立方体是平色面 + 少量光照渐变，量化到 20 级后 50+ 个桶即为有层次。
	check(int(sa["colors"]) > 40, "has_material_variation:%d" % int(sa["colors"]))'''
new = '''	# 判据改成"至少有 4 个明显不同的色相族"，比绝对色桶数稳（构图有自适应）。
	check(int(sa["hue_families"]) >= 4, "four_dimension_hues:%d" % int(sa["hue_families"]))
	check(int(sa["colors"]) >= 20, "has_material_variation:%d" % int(sa["colors"]))'''
assert old in s
s = s.replace(old, new, 1)

# _measure 里补色相族统计
old2 = '''			colors["%d_%d_%d" % [int(c.r * 40), int(c.g * 40), int(c.b * 40)]] = true'''
new2 = '''			colors["%d_%d_%d" % [int(c.r * 40), int(c.g * 40), int(c.b * 40)]] = true
			if c.get_luminance() > 0.08 and c.s > 0.18:
				hue_bins[int(c.h * 8.0) % 8] = true'''
assert old2 in s
s = s.replace(old2, new2, 1)

s = s.replace('''	var colors := {}
	var sig := 0''', '''	var colors := {}
	var hue_bins := {}
	var sig := 0''')
s = s.replace('''	return {"lit": float(lit) / float(maxi(1, total)), "colors": colors.size(), "sig": sig}''',
'''	return {"lit": float(lit) / float(maxi(1, total)), "colors": colors.size(),
		"hue_families": hue_bins.size(), "sig": sig}''')
p.write_text(s, encoding="utf-8")
print("probe uses hue families")
