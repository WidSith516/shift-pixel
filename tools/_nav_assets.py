from pathlib import Path
p = Path(r"D:\shift-pixel\tools\build_web_package.py")
src = p.read_text(encoding="utf-8")
old = """        '<a href="seed_inspector.html" style="color:#7ec0c1;text-decoration:none">Seed 检视器</a>'"""
new = """        '<a href="assets.html" style="color:#7ec0c1;text-decoration:none">体素资产</a>'
        '<a href="seed_inspector.html" style="color:#7ec0c1;text-decoration:none">Seed 检视器</a>'"""
if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("nav assets link added")
else:
    print("ANCHOR NOT FOUND")
