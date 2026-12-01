from pathlib import Path
h = Path(r"D:\shift-pixel\deliverables\design2\plan.html").read_text(encoding="utf-8")
# 找所有含 rail 的 CSS 规则
import re
for m in re.finditer(r'[^\n]*#rail[^{]*\{[^}]*\}', h):
    print(m.group(0)[:160])
    print("---")
