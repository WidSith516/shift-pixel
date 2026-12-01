import sys, json
sys.path.insert(0, r"D:\shift-pixel\tools")
from build_design_v2 import shell, OUT
from build_pages_v3 import EXTRA

CARDS = [
 ("plan.html","策划案","7 屏","<path d=\"M3 21 V9 L12 3 L21 9 V21 Z\"/>"),
 ("systems.html","系统与数值","6 屏","<path d=\"M4 20 H20 M6 20 V14 M10 20 V9 M14 20 V12 M18 20 V5\"/>"),
 ("cooperation.html","协作阻碍","6 屏","<path d=\"M4 12 H9 M15 12 H20\"/><circle cx=\"12\" cy=\"12\" r=\"3\"/>"),
 ("economy.html","经济·生存·经营","7 屏","<path d=\"M4 12 A8 8 0 1 1 12 20\"/><path d=\"M12 20 L8 16\"/>"),
 ("defenses.html","防御机制","6 屏","<path d=\"M12 3 L20 7 V13 C20 17 16 20 12 21 C8 20 4 17 4 13 V7 Z\"/>"),
 ("philosophy.html","理论与立场","5 屏","<circle cx=\"12\" cy=\"12\" r=\"9\"/><path d=\"M12 8 V13 M12 16 V17\"/>"),
 ("flow.html","流程与原型","5 屏","<path d=\"M4 6 H20 M4 12 H14 M4 18 H10\"/>"),
 ("status.html","实现状态","4 屏","<path d=\"M9 12 L11 14 L15 10\"/><circle cx=\"12\" cy=\"12\" r=\"9\"/>"),
]

cards_html = ""
for f, label, sub, icon in CARDS:
    cards_html += f"""<a href="{f}" style="text-decoration:none">
    <div class="uicard" style="height:100%;justify-content:center;align-items:center">
     <div style="width:52px;height:52px;border:1px solid #2a4048;border-radius:50%;display:flex;align-items:center;justify-content:center">
      <svg viewBox="0 0 24 24" style="width:24px;height:24px;fill:none;stroke:#9ed3b4;stroke-width:1.6">{icon}</svg>
     </div>
     <div class="tp">{label}</div><div class="st s-ok">{sub}</div>
    </div>
   </a>"""

I = f"""
<section class="screen">
 <div class="head"><span class="idx">SHIFT</span><h1>设计文档</h1><div class="rule"></div><span class="lbl">2026-11-09</span></div>
 <div class="body">
  <div style="display:grid;grid-template-columns:repeat(4,1fr);gap:16px;flex:1;align-content:center">
{cards_html}
  </div>
  <div style="text-align:center;color:#5f7271;font-size:12.5px;margin-top:10px">
   左侧圆点切换页面 · Tab 键收起边栏 · 方向键翻页
  </div>
 </div>
</section>"""

ICONS = ['<svg viewBox="0 0 24 24"><path d="M3 21 V9 L12 3 L21 9 V21 Z"/></svg>']
TITLES = ["索引"]
html = shell("设计文档", 1, I)
html = html.replace("</style>", EXTRA + "</style>", 1)
html = html.replace("<script>", "<script>window.__ICONS__=" + json.dumps(ICONS, ensure_ascii=False) + ";window.__TITLES__=" + json.dumps(TITLES, ensure_ascii=False) + ";\n", 1)
html = html.replace("<style>", "<style>\n@font-face{font-family:'SHIFT-CJK';src:url('font.ttf') format('truetype');font-display:swap}\n", 1)
html = html.replace('"Microsoft YaHei UI","Microsoft YaHei",sans-serif', '"SHIFT-CJK","Microsoft YaHei UI","Microsoft YaHei",sans-serif')
(OUT/"index.html").write_text(html, encoding="utf-8")
print("index.html", len(html))
