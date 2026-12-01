import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\root_graph_probe.gd")
s = p.read_text(encoding="utf-8")

# GDScript 不能直接对表达式切片：defence_sizes[:3]
old = '\tcheck(taper_ok and defence_sizes.size() >= 5, "deeper_is_thinner:%s" % str(defence_sizes[:3]))'
new = ('\tvar head_sizes: Array = defence_sizes.slice(0, 3)\n'
       '\tcheck(taper_ok and defence_sizes.size() >= 5, "deeper_is_thinner:%s" % str(head_sizes))')
assert old in s
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8")
print("slice fixed")
