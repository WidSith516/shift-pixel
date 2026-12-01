import pathlib
import re

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\root_graph_probe.gd")
s = p.read_text(encoding="utf-8")

# 我插入的 growth 段落重复了（被插了两次）。只保留最后一段，删掉前面重复的。
marker = "\t# 8. 生长：0.2 与 1.0 的可见几何量必须不同"
first = s.find(marker)
second = s.find(marker, first + 1)
if second != -1:
    # 找到第二段的结束（到 print("RT SUMMARY")
    end = s.find('\tprint("RT SUMMARY', second)
    s = s[:first] + s[end:]
    p.write_text(s, encoding="utf-8")
    print("removed duplicated growth block")
else:
    print("no duplicate growth block; checking count:", s.count("low_cubes"))
    print("decl occurrences:", len(re.findall(r"var low_cubes", s)))
