from pathlib import Path
h=Path(r"D:\shift-pixel\deliverables\design2\plan.html").read_text(encoding="utf-8")
print("screens:", h.count('class="screen"'))
print("icons:", h.count("window.__ICONS__"))
i=h.find("<script>")
print("script at",i)
print(h[i:i+150])
