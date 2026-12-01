from pathlib import Path
p = Path(r"D:\shift-pixel\tools\build_web_package.py")
src = p.read_text(encoding="utf-8")
old = """        '<a href="guide.html" style="color:#d9b983;text-decoration:none">操作指引</a>'"""
new = """        '<a href="design/index.html" style="color:#d9b983;text-decoration:none">策划案</a>'
        '<a href="guide.html" style="color:#d9b983;text-decoration:none">操作指引</a>'"""
if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("nav design link added")
else:
    print("ANCHOR NOT FOUND")
