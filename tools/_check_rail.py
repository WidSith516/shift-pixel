from pathlib import Path
for f in Path(r"D:\shift-pixel\deliverables\design2").glob("*.html"):
    h = f.read_text(encoding="utf-8")
    has_toggle = "railToggle" in h
    has_css = "#rail.collapsed" in h
    print(f"{f.name:18s} toggle={has_toggle} css={has_css}")
