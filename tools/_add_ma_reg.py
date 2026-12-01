import pathlib
p = pathlib.Path(r"D:\shift-pixel\tools\run_regression.ps1")
s = p.read_text(encoding="utf-8-sig")
old = "'ui_regression_probe', 'events_ui_probe', 'world_systems_probe', 'moss_audit_probe', 'closed_loop_probe'"
new = ("'ui_regression_probe', 'events_ui_probe', 'world_systems_probe', "
       "'maker_assets_probe', 'moss_audit_probe', 'closed_loop_probe'")
assert old in s
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8-sig")
print("maker_assets_probe added")