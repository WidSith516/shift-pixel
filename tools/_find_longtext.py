from pathlib import Path
import re
for f in Path(r"D:\shift-pixel\prototype").glob("*.gd"):
    src = f.read_text(encoding="utf-8", errors="replace")
    for i, line in enumerate(src.split("\n"), 1):
        # 找含中文且长度较长的字符串字面量
        for m in re.finditer(r'"([^"\\]{60,})"', line):
            t = m.group(1)
            if any('\u4e00' <= c <= '\u9fff' for c in t):
                print(f"{f.name}:{i}: {t[:70]}...")
