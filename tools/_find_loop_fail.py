from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\tests\closed_loop_probe.gd")
src = p.read_text(encoding="utf-8")
import re
for m in re.finditer(r'check\([^\n]*,\s*"([^"]+)"', src):
    print("CHECK:", m.group(1))
