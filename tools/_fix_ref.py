from pathlib import Path
h=Path(r"D:\shift-pixel\deliverables\design2\defenses.html").read_text(encoding="utf-8")
h=h.replace("const icons=SCREEN_ICONS;","const icons=window.__ICONS__;")
h=h.replace("n.title=SCREEN_TITLES[i]||'';","n.title=(window.__TITLES__[i])||'';")
Path(r"D:\shift-pixel\deliverables\design2\defenses.html").write_text(h,encoding="utf-8")
print("fixed refs")
