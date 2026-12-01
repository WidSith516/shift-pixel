from pathlib import Path
d = Path(r"D:\shift-pixel\deliverables\design2")
for f in d.glob("*.html"):
    h = f.read_text(encoding="utf-8")
    if "font.ttf" not in h:
        h = h.replace("<style>", "<style>\n@font-face{font-family:'SHIFT-CJK';src:url('font.ttf') format('truetype');font-display:swap}\n", 1)
        h = h.replace('"Microsoft YaHei UI","Microsoft YaHei",sans-serif', '"SHIFT-CJK","Microsoft YaHei UI","Microsoft YaHei",sans-serif')
        f.write_text(h, encoding="utf-8")
        print("font:", f.name)
