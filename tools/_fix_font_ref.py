from pathlib import Path
import re
d = Path(r"D:\shift-pixel\deliverables\design2")
for f in d.glob("*.html"):
    h = f.read_text(encoding="utf-8")
    # 移除内嵌的 @font-face
    h = re.sub(r"@font-face\{font-family:'SHIFT-CJK';src:url\(data:font/ttf;base64,[^)]*\)[^}]*\}\n?", "", h)
    # 插入外部引用
    if "font.ttf" not in h:
        h = h.replace("<style>", "<style>\n@font-face{font-family:'SHIFT-CJK';src:url('font.ttf') format('truetype');font-display:swap}\n", 1)
    f.write_text(h, encoding="utf-8")
    print(f.name, "size MB:", round(len(h)/1024/1024,2))
