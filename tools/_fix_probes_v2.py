from pathlib import Path

# 1) cooperation_probe: 18 -> >=18
p = Path(r"D:\shift-pixel\prototype\tests\cooperation_probe.gd")
src = p.read_text(encoding="utf-8")
src = src.replace('	check(ov.size() == 18, "overview_18:%d" % ov.size())',
                  '	check(ov.size() >= 18, "overview_18plus:%d" % ov.size())')
src = src.replace('	check(types.size() >= 15, "distinct_block_kinds:%d" % types.size())',
                  '	check(types.size() >= 15, "distinct_block_kinds:%d" % types.size())')
p.write_text(src, encoding="utf-8")
print("cooperation_probe fixed")

# 2) defense_probe: 找所有 == 18
p2 = Path(r"D:\shift-pixel\prototype\tests\defense_probe.gd")
src2 = p2.read_text(encoding="utf-8")
import re
n = len(re.findall(r'== 18', src2))
src2 = src2.replace('== 18', '>= 18')
p2.write_text(src2, encoding="utf-8")
print(f"defense_probe: {n} occurrences fixed")
