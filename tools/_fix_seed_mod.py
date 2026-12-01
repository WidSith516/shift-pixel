import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_panel.gd")
s = p.read_text(encoding="utf-8")

# GDScript 的 % 不能用于 float（这是取模运算符，不是格式化）。
old = '''		"seed": float(hash(str(p.get("id", "")))) % 997.0 / 997.0,'''
new = '''		"seed": fposmod(float(absi(hash(str(p.get("id", ""))))), 997.0) / 997.0,'''
assert old in s
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8")
print("seed modulo fixed")