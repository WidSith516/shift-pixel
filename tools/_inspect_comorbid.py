import pathlib
import re

proto = pathlib.Path(r"D:\shift-pixel\prototype")
s = (proto / "comorbidity.gd").read_text(encoding="utf-8")
keys = re.findall(r'^\t"([a-z_]+)":\s*\{', s, re.M)
print("comorbidity ids:", keys)

# 取一个条件看字段
m = re.search(r'^\t"([a-z_]+)":\s*\{(.*?)^\t\},', s, re.S | re.M)
if m:
    print("sample", m.group(1), ":", re.sub(r"\s+", " ", m.group(2))[:300])

c = (proto / "collapse_system.gd").read_text(encoding="utf-8")
m2 = re.search(r'"denial":\s*\{(.*?)\}', c, re.S)
if m2:
    print("defense denial:", re.sub(r"\s+", " ", m2.group(1))[:400])
