import pathlib
import re

proto = pathlib.Path(r"D:\shift-pixel\prototype")
s = (proto / "comorbidity.gd").read_text(encoding="utf-8")
# conditions 变量长什么样
i = s.find("conditions")
print(s[i:i + 600])
print("----- 所有 \"xxx\": { 形式的键（不限定缩进）")
keys = re.findall(r'"([a-z_]{3,})":\s*\{', s)
seen = []
for k in keys:
    if k not in seen:
        seen.append(k)
print(seen)
