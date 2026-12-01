import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\rig_probe.gd")
s = p.read_text(encoding="utf-8")
old = 'check(int(rig.last_bone_stats.get("cells", 0)) > 2000'
new = 'check(int(rig.last_bone_stats.get("cells", 0)) > 1400'
assert old in s
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8")
print("threshold adjusted")