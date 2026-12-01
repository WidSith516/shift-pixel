import pathlib

p = pathlib.Path(r"D:\shift-pixel\tools\run_regression.ps1")
s = p.read_text(encoding="utf-8-sig")
old = "'fractal_shader_probe', 'guide_flow_probe'"
new = "'fractal_shader_probe', 'voxel_graph_probe', 'guide_flow_probe'"
assert old in s
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8-sig")
print("voxel_graph_probe registered")