import sys, json
sys.path.insert(0, r"D:\shift-pixel\tools")
from build_design_v2 import shell, OUT
from build_pages_v3 import EXTRA

# 重新读旧的 defenses.html，提取 screens 部分
from pathlib import Path
old = Path(r"D:\shift-pixel\deliverables\design2\defenses.html").read_text(encoding="utf-8")
import re
# 提取 <div id="stage"> 到 </div> 的 screens
m = re.search(r'<div id="stage">\n(.*?)\n</div>\n<div id="foot">', old, re.S)
if not m:
    print("CANNOT EXTRACT")
    sys.exit(1)
screens_html = m.group(1)

ICONS = [
 '<svg viewBox="0 0 24 24"><path d="M12 3 L20 7 V13 C20 17 16 20 12 21 C8 20 4 17 4 13 V7 Z"/></svg>',
 '<svg viewBox="0 0 24 24"><circle cx="12" cy="8" r="4"/><path d="M4 21 C4 16 8 14 12 14 C16 14 20 16 20 21"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M3 12 H21"/><path d="M7 8 V16"/><path d="M17 8 V16"/></svg>',
 '<svg viewBox="0 0 24 24"><rect x="3" y="3" width="7" height="7"/><rect x="14" y="3" width="7" height="7"/><rect x="3" y="14" width="7" height="7"/><rect x="14" y="14" width="7" height="7"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M4 20 V10"/><path d="M10 20 V4"/><path d="M16 20 V13"/><path d="M22 20 V7"/></svg>',
 '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="9"/><path d="M12 3 V21 M3 12 H21"/></svg>',
]
TITLES = ["防御总览","作用对象","参数","18 种","行为谱","可见层"]
html = shell("防御机制", 6, screens_html)
html = html.replace("</style>", EXTRA + "</style>", 1)
html = html.replace("<script>", "<script>window.__ICONS__=" + json.dumps(ICONS, ensure_ascii=False) + ";window.__TITLES__=" + json.dumps(TITLES, ensure_ascii=False) + ";\n", 1)
html = html.replace("<style>", "<style>\n@font-face{font-family:'SHIFT-CJK';src:url('font.ttf') format('truetype');font-display:swap}\n", 1)
html = html.replace('"Microsoft YaHei UI","Microsoft YaHei",sans-serif', '"SHIFT-CJK","Microsoft YaHei UI","Microsoft YaHei",sans-serif')
(OUT/"defenses.html").write_text(html, encoding="utf-8")
print("defenses regenerated", len(html))
