import sys, json
sys.path.insert(0, r"D:\shift-pixel\tools")
from build_design_v2 import shell, OUT
from build_pages_v3 import EXTRA

CARDS = [
 ("core.html","核心策划案","8 屏","<path d=\"M4 6 H20 M4 12 H20 M4 18 H14\"/>","c1"),
 ("psyche.html","精神障碍与防御","8 屏","<path d=\"M12 3 L20 7 V13 C20 17 16 20 12 21 C8 20 4 17 4 13 V7 Z\"/>","c1"),
 ("psyche_graph.html","精神图谱","6 屏","<circle cx=\"12\" cy=\"12\" r=\"3\"/><circle cx=\"12\" cy=\"12\" r=\"8\"/>","c1"),
 ("plan.html","策划案","7 屏","<path d=\"M3 21 V9 L12 3 L21 9 V21 Z\"/>","c2"),
 ("systems.html","系统与数值","6 屏","<path d=\"M4 20 H20 M6 20 V14 M10 20 V9 M14 20 V12 M18 20 V5\"/>","c2"),
 ("cooperation.html","协作阻碍","6 屏","<path d=\"M4 12 H9 M15 12 H20\"/><circle cx=\"12\" cy=\"12\" r=\"3\"/>","c2"),
 ("economy.html","经济·生存·经营","7 屏","<path d=\"M4 12 A8 8 0 1 1 12 20\"/>","c2"),
 ("audiovisual.html","音画设计","6 屏","<circle cx=\"12\" cy=\"12\" r=\"9\"/><path d=\"M12 3 V21 M3 12 H21\"/>","c3"),
 ("defenses.html","防御机制","6 屏","<path d=\"M12 3 L20 7 V13 C20 17 16 20 12 21\"/>","c3"),
 ("philosophy.html","理论与立场","5 屏","<circle cx=\"12\" cy=\"12\" r=\"9\"/><path d=\"M12 8 V13 M12 16 V17\"/>","c3"),
 ("flow.html","流程与原型","5 屏","<path d=\"M4 6 H20 M4 12 H14 M4 18 H10\"/>","c4"),
 ("status.html","实现状态","4 屏","<path d=\"M9 12 L11 14 L15 10\"/>","c4"),
]
cards = ""
for f, label, sub, icon, cls in CARDS:
    cards += f'''<a href="{f}" style="text-decoration:none">
    <div class="uicard {cls}" style="height:100%;justify-content:center;align-items:center">
     <div class="ico"><svg viewBox="0 0 24 24">{icon}</svg></div>
     <div class="tp">{label}</div><div class="st s-ok">{sub}</div>
    </div></a>'''

I = f"""
<section class="screen">
 <div class="head"><span class="idx">SHIFT</span><h1>设计文档</h1><div class="rule"></div><span class="lbl">2026-11-10</span></div>
 <div class="body">
  <div class="docgrid">{cards}</div>
  <div class="hint">圆点切页 · Tab 收起边栏 · 方向键翻页</div>
 </div>
</section>"""

CSS = """
.docgrid{display:grid;grid-template-columns:repeat(4,1fr);gap:12px;flex:1;align-content:center}
.ico{width:44px;height:44px;border:1px solid #2a4048;border-radius:50%;display:flex;align-items:center;justify-content:center}
.ico svg{width:20px;height:20px;fill:none;stroke:#9ed3b4;stroke-width:1.6;stroke-linecap:round;stroke-linejoin:round}
.c1{border-color:#3d6b58;background:linear-gradient(160deg,#1a3028,#15222b)}
.hint{text-align:center;color:#5f7271;font-size:12.5px;margin-top:10px}
"""

ICONS = ['<svg viewBox="0 0 24 24"><path d="M3 21 V9 L12 3 L21 9 V21 Z"/></svg>']
TITLES = ["索引"]
html = shell("设计文档", 1, I)
html = html.replace("</style>", EXTRA + CSS + "</style>", 1)
html = html.replace("<script>", "<script>window.__ICONS__=" + json.dumps(ICONS, ensure_ascii=False) + ";window.__TITLES__=" + json.dumps(TITLES, ensure_ascii=False) + ";\n", 1)
html = html.replace("<style>", "<style>\n@font-face{font-family:'SHIFT-CJK';src:url('font.ttf') format('truetype');font-display:swap}\n", 1)
html = html.replace('"Microsoft YaHei UI","Microsoft YaHei",sans-serif', '"SHIFT-CJK","Microsoft YaHei UI","Microsoft YaHei",sans-serif')
(OUT/"index.html").write_text(html, encoding="utf-8")
print("index.html", len(html))
