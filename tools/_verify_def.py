from pathlib import Path
h=Path(r"D:\shift-pixel\deliverables\design2\defenses.html").read_text(encoding="utf-8")
i=h.find("<script>")
print("script context:")
print(h[i:i+300])
print()
print("SCREEN_ICONS inside style?", h[:i].count("<style>") > h[:i].count("</style>"))
print("has window.__ICONS__:", "window.__ICONS__" in h)
print("screens count:", h.count('class="screen"'))
