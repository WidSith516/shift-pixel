from pathlib import Path
# 把 build_profile 改成 static
p = Path(r"D:\shift-pixel\prototype\comorbidity.gd")
src = p.read_text(encoding="utf-8")
src = src.replace('func build_profile(combo: Array) -> Dictionary:', 'static func build_profile(combo: Array) -> Dictionary:')
p.write_text(src, encoding="utf-8")
print("build_profile static")
