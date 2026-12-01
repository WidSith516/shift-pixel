from pathlib import Path
import re
d = Path(r"D:\shift-pixel\deliverables\design2")
fontcss = (d/"_font.css").read_text(encoding="utf-8")
for f in d.glob("*.html"):
    h = f.read_text(encoding="utf-8")
    if "SHIFT-CJK" in h:
        continue
    h = h.replace("<style>", "<style>\n" + fontcss, 1)
    h = h.replace('"Microsoft YaHei UI","Microsoft YaHei",sans-serif', '"SHIFT-CJK","Microsoft YaHei UI","Microsoft YaHei",sans-serif')
    f.write_text(h, encoding="utf-8")
    print("font injected:", f.name)
