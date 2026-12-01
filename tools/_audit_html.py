import re
from pathlib import Path
h=Path(r"D:\shift-pixel\deliverables\SHIFT_体素资产图鉴.html").read_text(encoding="utf-8")
print("img count:", h.count("data:image/png"))
print("asset sections:", h.count('class="asset"'))
secs = re.findall(r'<h2>([^<]+)\s*<span', h)
print("assets in catalog:", secs)
