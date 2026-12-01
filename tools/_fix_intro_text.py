import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\main.gd")
s = p.read_text(encoding="utf-8")

# 开场说明里写死「六名居民」。人数现在由剧本决定（5–12），改成动态。
old = "六名居民同时承担岗位，也拥有自己的关系、边界、自述与过往。"
new = "居民同时承担岗位，也拥有自己的关系、边界、自述与过往。"

if old in s:
    s = s.replace(old, new, 1)
    print("intro copy de-hardcoded")
else:
    print("WARN: exact intro sentence not found")

p.write_text(s, encoding="utf-8")

# FOCUS_RESIDENTS 用的是旧人名（lin/ji/qiao），与工厂生成的 resident_01 不匹配。
# 直接删掉这张死表，避免以后有人误用。
p2 = pathlib.Path(r"D:\shift-pixel\prototype\sim.gd")
s2 = p2.read_text(encoding="utf-8")
import re
m = re.search(r'const FOCUS_RESIDENTS = \[\[[^\n]*\]\]\n', s2)
if m:
    s2 = s2.replace(m.group(0), "", 1)
    p2.write_text(s2, encoding="utf-8")
    print("removed dead FOCUS_RESIDENTS table")
else:
    print("FOCUS_RESIDENTS not matched")