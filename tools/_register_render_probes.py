import pathlib

# 1) headless 跳过时也要打印 SUMMARY，否则回归器会把它当成"无结果=失败"
p = pathlib.Path(r"D:\shift-pixel\prototype\tests\avatar_render_probe.gd")
s = p.read_text(encoding="utf-8")
old = '''		print("AR skipped: headless (dummy renderer cannot verify pixels)")
		quit(0)
		return'''
new = '''		print("AR skipped: headless (dummy renderer cannot verify pixels)")
		print("AR SUMMARY | passes=0 failures=0 skipped=1")
		quit(0)
		return'''
assert old in s
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8")
print("avatar_render_probe: summary on skip")

# 2) 注册两个新探针
p2 = pathlib.Path(r"D:\shift-pixel\tools\run_regression.ps1")
s2 = p2.read_text(encoding="utf-8-sig")
old2 = "'rig_probe', 'guide_flow_probe', 'data_dock_probe'"
new2 = "'rig_probe', 'avatar_render_probe', 'fractal_shader_probe', 'guide_flow_probe', 'data_dock_probe'"
assert old2 in s2
s2 = s2.replace(old2, new2, 1)
p2.write_text(s2, encoding="utf-8-sig")
print("render + fractal probes registered")