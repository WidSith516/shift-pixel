import pathlib
p = pathlib.Path(r"D:\shift-pixel\tools\run_regression.ps1")
s = p.read_text(encoding="utf-8-sig")
old = "'maker_assets_probe', 'voxel_body_probe', 'moss_audit_probe'"
new = "'maker_assets_probe', 'voxel_body_probe', 'avatar_detail_probe', 'guide_flow_probe', 'moss_audit_probe'"
assert old in s
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8-sig")
print("avatar_detail_probe + guide_flow_probe registered")