from pathlib import Path
h=Path(r"D:\shift-pixel\deliverables\design2\defenses.html").read_text(encoding="utf-8")
i=h.find("SCREEN_ICONS")
print("context around SCREEN_ICONS:")
print(h[max(0,i-120):i+200])
print()
print("inside style?", h[:i].count("<style>") > h[:i].count("</style>"))
