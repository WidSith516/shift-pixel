from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\tests\visibility_probe.gd")
src = p.read_text(encoding="utf-8")
old = '''		sim.state.locations[str(p.id)] = 0'''
new = '''		sim.state.locations[str(p.id)] = 0
	# 名单替换后必须重建 ecology，否则 actors 里还是旧六人
	shell.ecology.setup(sim)'''
if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("probe fixed")
else:
    print("ANCHOR NOT FOUND")
