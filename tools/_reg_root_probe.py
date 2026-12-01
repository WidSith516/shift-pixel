import pathlib

p = pathlib.Path(r"D:\shift-pixel\tools\run_regression.ps1")
s = p.read_text(encoding="utf-8-sig")
old = "'graph_3d_probe', 'guide_flow_probe'"
new = "'graph_3d_probe', 'root_graph_probe', 'guide_flow_probe'"
assert old in s
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8-sig")
print("root_graph_probe registered")
