from pathlib import Path
h = Path(r"D:\shift-pixel\deliverables\design2\plan.html").read_text(encoding="utf-8")
i = h.find("#rail{")
print(h[i:i+700])
