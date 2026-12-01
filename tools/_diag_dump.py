import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\rig_probe.gd")
s = p.read_text(encoding="utf-8")
old = '\t\tvar want := float(rig.last_bone_stats.get("cell", 0.035)) * 0.96'
new = ('\t\tprint("  XF basis=", xf.basis, " origin=", xf.origin)\n'
       '\t\tvar want := float(rig.last_bone_stats.get("cell", 0.035)) * 0.96')
assert old in s
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8")
print("diag inserted")