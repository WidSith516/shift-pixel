import pathlib
p = pathlib.Path(r"D:\shift-pixel\prototype\tests\phase2_property_sweep.gd")
s = p.read_text(encoding="utf-8")
old = 'const CORRIDOR_KINDS:=["ring","spur","lane","cross","spine"]'
new = 'const CORRIDOR_KINDS:=["ring","spur","lane","cross","spine","link","core"]'
assert old in s, [l for l in s.splitlines() if "CORRIDOR_KINDS" in l]
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8")
print("ok", new)
