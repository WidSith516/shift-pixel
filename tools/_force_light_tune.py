import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_root_view.gd")
s = p.read_text(encoding="utf-8")

# rim_energy 仍是 0.55 —— 我的替换没命中（原文用了不同缩进/写法）。
# 直接用正则式字符串替换兜底。
import re

before = s
s = re.sub(r"rim_light\.light_energy\s*=\s*[\d.]+", "rim_light.light_energy = 1.10", s)
s = re.sub(r'bounce_light\.light_energy\s*=\s*[\d.]+', "bounce_light.light_energy = 0.45", s)
s = re.sub(r'key_light\.light_energy\s*=\s*[\d.]+', "key_light.light_energy = 1.10", s)
s = s.replace('rim_light.light_color = Color("7fa8b8")', 'rim_light.light_color = Color("6fa0c0")')
p.write_text(s, encoding="utf-8")
print("changed:", before != s)
for line in s.splitlines():
    if "light_energy" in line or "light_color" in line:
        print("  ", line.strip())
