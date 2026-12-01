from pathlib import Path
import base64
font = Path(r"D:\shift-pixel\prototype\fonts\FusionPixel-zh-hans.ttf")
b64 = base64.b64encode(font.read_bytes()).decode()
css = "@font-face{font-family:'SHIFT-CJK';src:url(data:font/ttf;base64," + b64 + ") format('truetype');font-weight:400;font-display:swap}\n"
Path(r"D:\shift-pixel\deliverables\design2\_font.css").write_text(css, encoding="utf-8")
print("font css MB:", round(len(css)/1024/1024,2))
