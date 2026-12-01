import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_graph_spec.gd")
s = p.read_text(encoding="utf-8")
old = '"w": weight, "weight": weight})'
new = '"w": weight, "weight": weight, "age": age})'
assert old in s
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8")
print("age recorded on evidence nodes")