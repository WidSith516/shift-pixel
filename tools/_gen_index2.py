import sys, json
sys.path.insert(0, r"D:\shift-pixel\tools")
from build_design_v2 import shell, OUT
from build_pages_v3 import EXTRA

I = """
<section class="screen">
 <div class="head"><span class="idx">SHIFT</span><h1>设计文档</h1><div class="rule"></div><span class="lbl">2026-11-09</span></div>
 <div class="body">
  <div style="display:grid;grid-template-columns:repeat(5,1fr);gap:16px;flex:1;align-content:center">
   <a href="plan.html" style="text-decoration:none">
    <div class="uicard" style="height:100%;justify-content:center;align-items:center">
     <div style="width:52px;height:52px;border:1px solid #2a4048;border-radius:50%;display:flex;align-items:center;justify-content:center">
      <svg viewBox="0 0 24 24" style="width:24px;height:24px;fill:none;stroke:#9ed3b4;stroke-width:1.6"><path d="M3 21 V9 L12 3 L21 9 V21 Z"/></svg>
     </div>
     <div class="tp">策划案</div><div class="st s-ok">7 屏</div>
    </div>
   </a>
   <a href="systems.html" style="text-decoration:none">
    <div class="uicard" style="height:100%;justify-content:center;align-items:center">
     <div style="width:52px;height:52px;border:1px solid #2a4048;border-radius:50%;display:flex;align-items:center;justify-content:center">
      <svg viewBox="0 0 24 24" style="width:24px;height:24px;fill:none;stroke:#9ed3b4;stroke-width:1.6"><path d="M4 20 H20 M6 20 V14 M10 20 V9 M14 20 V12 M18 20 V5"/></svg>
     </div>
     <div class="tp">系统与数值</div><div class="st s-ok">6 屏</div>
    </div>
   </a>
   <a href="defenses.html" style="text-decoration:none">
    <div class="uicard" style="height:100%;justify-content:center;align-items:center">
     <div style="width:52px;height:52px;border:1px solid #2a4048;border-radius:50%;display:flex;align-items:center;justify-content:center">
      <svg viewBox="0 0 24 24" style="width:24px;height:24px;fill:none;stroke:#9ed3b4;stroke-width:1.6"><path d="M12 3 L20 7 V13 C20 17 16 20 12 21 C8 20 4 17 4 13 V7 Z"/></svg>
     </div>
     <div class="tp">防御机制</div><div class="st s-ok">6 屏 · 18 种</div>
    </div>
   </a>
   <a href="flow.html" style="text-decoration:none">
    <div class="uicard" style="height:100%;justify-content:center;align-items:center">
     <div style="width:52px;height:52px;border:1px solid #2a4048;border-radius:50%;display:flex;align-items:center;justify-content:center">
      <svg viewBox="0 0 24 24" style="width:24px;height:24px;fill:none;stroke:#9ed3b4;stroke-width:1.6"><path d="M4 6 H20 M4 12 H14 M4 18 H10"/></svg>
     </div>
     <div class="tp">流程与原型</div><div class="st s-ok">5 屏</div>
    </div>
   </a>
   <a href="status.html" style="text-decoration:none">
    <div class="uicard" style="height:100%;justify-content:center;align-items:center">
     <div style="width:52px;height:52px;border:1px solid #2a4048;border-radius:50%;display:flex;align-items:center;justify-content:center">
      <svg viewBox="0 0 24 24" style="width:24px;height:24px;fill:none;stroke:#9ed3b4;stroke-width:1.6"><circle cx="12" cy="12" r="9"/><path d="M12 8 V13 M12 16 V17"/></svg>
     </div>
     <div class="tp">实现状态</div><div class="st s-ok">4 屏 · 26 系统</div>
    </div>
   </a>
  </div>
 </div>
</section>
"""

ICONS = ['<svg viewBox="0 0 24 24"><path d="M3 21 V9 L12 3 L21 9 V21 Z"/></svg>']
TITLES = ["索引"]
html = shell("设计文档", 1, I)
html = html.replace("</style>", EXTRA + "</style>", 1)
html = html.replace("<script>", "<script>window.__ICONS__=" + json.dumps(ICONS, ensure_ascii=False) + ";window.__TITLES__=" + json.dumps(TITLES, ensure_ascii=False) + ";\n", 1)
(OUT/"index.html").write_text(html, encoding="utf-8")
print("index.html", len(html))
