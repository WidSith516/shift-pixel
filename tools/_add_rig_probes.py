import pathlib
p = pathlib.Path(r"D:\shift-pixel\tools\run_regression.ps1")
s = p.read_text(encoding="utf-8-sig")
old = "'avatar_detail_probe', 'guide_flow_probe'"
new = "'avatar_detail_probe', 'rig_probe', 'guide_flow_probe', 'data_dock_probe'"
assert old in s
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8-sig")
print("rig_probe + data_dock_probe registered")