from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\tests\disorder_social_probe.gd")
src = p.read_text(encoding="utf-8")
# 所有 var x := _make(...) 改成显式 Dictionary
import re
src = re.sub(r'var (\w+) := _make\(', r'var \1: Dictionary = _make(', src)
# 其它可能的推断问题
src = src.replace('var base := 0.5', 'var base: float = 0.5')
p.write_text(src, encoding="utf-8")
print("typed")
