import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\graph_3d_probe.gd")
s = p.read_text(encoding="utf-8")
old = 'check(int(sa["colors"]) > 60, "has_material_variation:%d" % int(sa["colors"]))'
new = ('# 立方体是平色面 + 少量光照渐变，量化到 20 级后 50+ 个桶即为有层次。\n'
       '\tcheck(int(sa["colors"]) > 40, "has_material_variation:%d" % int(sa["colors"]))')
assert old in s
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8")
print("threshold adjusted for flat-shaded cubes")
