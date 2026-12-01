from pathlib import Path
h=Path(r"D:\shift-pixel\deliverables\SHIFT_体素资产图鉴.html").read_text(encoding="utf-8")
print("img count:", h.count("data:image/png"))
print("sections:", h.count('class="asset"'))
