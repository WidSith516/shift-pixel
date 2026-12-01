from pathlib import Path
p = Path(r"D:\shift-pixel\tools\build_web_package.py")
src = p.read_text(encoding="utf-8")
old = """        '<a href="design/index.html" style="color:#d9b983;text-decoration:none">策划案</a>'"""
new = """        '<a href="design2/index.html" style="color:#d9b983;text-decoration:none">设计文档</a>'
        '<a href="design2/defenses.html" style="color:#d9b983;text-decoration:none">防御</a>'"""
if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("nav updated")
else:
    print("ANCHOR NOT FOUND")
