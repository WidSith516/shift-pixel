import sys
sys.path.insert(0, r"D:\shift-pixel\tools")
from build_design_v2 import shell, OUT

ICONS = [
 '<svg viewBox="0 0 24 24"><path d="M12 3 L20 7 V13 C20 17 16 20 12 21 C8 20 4 17 4 13 V7 Z"/></svg>',
 '<svg viewBox="0 0 24 24"><circle cx="12" cy="8" r="4"/><path d="M4 21 C4 16 8 14 12 14 C16 14 20 16 20 21"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M3 12 H21"/><path d="M7 8 V16"/><path d="M17 8 V16"/></svg>',
 '<svg viewBox="0 0 24 24"><rect x="3" y="3" width="7" height="7"/><rect x="14" y="3" width="7" height="7"/><rect x="3" y="14" width="7" height="7"/><rect x="14" y="14" width="7" height="7"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M4 20 V10"/><path d="M10 20 V4"/><path d="M16 20 V13"/><path d="M22 20 V7"/></svg>',
 '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="9"/><path d="M12 3 V21 M3 12 H21"/></svg>',
]
TITLES = ["防御总览","作用对象","参数","18 种","行为谱","可见层"]

screens = []

# 屏 1：防御总览 — 18 个盾牌矩阵
grid = ""
for i in range(18):
    grid += f'<div class="shield" data-i="{i}"><div class="sh"></div><span>{i+1}</span></div>'
screens.append(f"""
<section class="screen">
 <div class="head"><span class="idx">01 / 06</span><h1>防御总览</h1><div class="rule"></div>
  <span class="lbl">18 种</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>防御机制矩阵 · 客體關係取向</h3>
   <div class="matrix">{grid}</div>
  </div>
 </div>
</section>""")

# 屏 2：作用对象 — 7 类目标的环形图
targets = [("自己",7,"#9ed3b4"),("具体的人",6,"#e0bd7c"),("权力者",1,"#7fb2c9"),
           ("群体",1,"#b39ac9"),("地点",1,"#e39a86"),("环境",1,"#8fa5a3"),("更弱者",1,"#d4a0c0")]
bars = ""
for name,n,c in targets:
    w = n/7*100
    bars += f'<div class="tbar"><span class="tname">{name}</span><div class="track"><div class="fill" style="width:{w}%;background:{c}"></div></div><span class="tnum">{n}</span></div>'
screens.append(f"""
<section class="screen">
 <div class="head"><span class="idx">02 / 06</span><h1>作用对象</h1><div class="rule"></div>
  <span class="lbl">防谁</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>防御指向谁 · 分布</h3>
   {bars}
  </div>
  <div class="chart" style="height:150px">
   <h3>读法</h3>
   <div class="legend">
    <div><b style="color:#9ed3b4">●</b> 自己 — 防的是承认自己的某部分</div>
    <div><b style="color:#e0bd7c">●</b> 具体的人 — 对象会变，类型固定</div>
    <div><b style="color:#7fb2c9">●</b> 权力者 — 换谁当权都一样</div>
   </div>
  </div>
 </div>
</section>""")

# 屏 3：参数 — 18 种防御的雷达式条形
params_html = ""
for i,(name,inten,dur,esc) in enumerate([
 ("理智化",0.55,2,1.4),("投射",0.75,3,1.7),("反向形成",0.65,3,1.5),("幽默",0.40,1,1.2),
 ("升华",0.50,4,1.3),("否认",0.85,4,1.8),("分裂",0.90,3,2.0),("情感隔离",0.70,4,1.2),
 ("回避",0.60,3,1.1),("疏离",0.55,3,1.4),("检查",0.50,2,1.3),("躯体化",0.60,3,1.5),
 ("扫描",0.75,4,1.6),("理想化",0.80,4,1.9),("贬低",0.85,3,1.8),("全能控制",0.70,4,1.6),
 ("被动攻击",0.65,3,1.5),("向攻击者认同",0.90,4,2.0)]):
    params_html += f'''<div class="prow">
  <span class="pname">{name}</span>
  <div class="pbar"><div class="pfill" style="width:{inten*100}%"></div></div>
  <span class="pnum">{inten:.2f}</span>
  <span class="pdur">{dur}段</span>
  <span class="pesc">×{esc}</span>
</div>'''
screens.append(f"""
<section class="screen">
 <div class="head"><span class="idx">03 / 06</span><h1>参数</h1><div class="rule"></div>
  <span class="lbl">强度 / 持续 / 放大</span></div>
 <div class="body">
  <div class="chart" style="flex:1;overflow:auto">
   <h3>每个防御的数值</h3>
   {params_html}
  </div>
 </div>
</section>""")

# 屏 4：18 种防线 — 卡片网格，图为主
cards = ""
for name,target,cost in [
 ("理智化","自己","靠近不了"),("投射","具体的人","推远"),("反向形成","具体的人","真话难说"),
 ("幽默","群体","分不清"),("升华","自己","一直在撑"),("否认","自己","拖到倒下"),
 ("分裂","具体的人","关系不稳"),("情感隔离","自己","以为不在乎"),("回避","地点","一直没处理"),
 ("疏离","自己","难以靠近"),("检查","自己","不信自己"),("躯体化","自己","被当抱怨"),
 ("扫描","环境","无法休息"),("理想化","具体的人","塌得快"),("贬低","具体的人","失去修复"),
 ("全能控制","自己","累垮"),("被动攻击","具体的人","责任不清"),("向攻击者认同","更弱者","传下去")]:
    cards += f'''<div class="dcard"><div class="dname">{name}</div>
      <div class="dmeta"><span class="dt">{target}</span><span class="dc">{cost}</span></div></div>'''
screens.append(f"""
<section class="screen">
 <div class="head"><span class="idx">04 / 06</span><h1>18 种</h1><div class="rule"></div>
  <span class="lbl">名称 · 对象 · 代价</span></div>
 <div class="body">
  <div class="dgrid">{cards}</div>
 </div>
</section>""")

# 屏 5：行为谱 — 频率条形
freq = [("扫描",7,0.75),("检查",5,0.50),("回避",4,0.60),("理智化",3,0.55),("情感隔离",2,0.70)]
freq_html = ""
for name,n,inten in freq:
    freq_html += f'''<div class="frow">
  <span class="fname">{name}</span>
  <div class="fblocks">{"".join('<div class="fb" style="opacity:%.2f"></div>' % (0.3+0.7*inten) for _ in range(n))}</div>
  <span class="fnum">{n} 次</span>
</div>'''
screens.append(f"""
<section class="screen">
 <div class="head"><span class="idx">05 / 06</span><h1>行为谱</h1><div class="rule"></div>
  <span class="lbl">频率 · 强度</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>这个人的行为频率</h3>
   {freq_html}
  </div>
  <div class="chart" style="height:120px">
   <h3>不是标签，是次数</h3>
   <div style="color:#8fa5a3;font-size:14px">同一行为出现几次、持续几段、强度多少。不写“他有问题”。</div>
  </div>
 </div>
</section>""")

# 屏 6：可见层 — 分层图
screens.append("""
<section class="screen">
 <div class="head"><span class="idx">06 / 06</span><h1>可见层</h1><div class="rule"></div>
  <span class="lbl">你看到多少</span></div>
 <div class="body">
  <div class="layers">
   <div class="layer l0"><div class="lnum">0</div><div class="lname">什么都看不到</div><div class="ldesc">没有行为记录</div></div>
   <div class="layer l1"><div class="lnum">1</div><div class="lname">一次行为</div><div class="ldesc">出现了，但不成模式</div></div>
   <div class="layer l2"><div class="lnum">2</div><div class="lname">重复 3 次</div><div class="ldesc">一种行为反复出现</div></div>
   <div class="layer l3"><div class="lnum">3</div><div class="lname">多种成模式</div><div class="ldesc">两种以上行为各 3 次</div></div>
  </div>
  <div class="chart" style="height:110px">
   <h3>任何层都不出现</h3>
   <div class="banned">抑郁 · 焦虑 · 障碍 · 诊断 · 症状 · 创伤后应激 · 解离 · 强迫</div>
  </div>
 </div>
</section>""")

EXTRA_CSS = """
.matrix{display:grid;grid-template-columns:repeat(6,1fr);gap:12px;flex:1}
.shield{display:flex;flex-direction:column;align-items:center;gap:6px;cursor:default}
.sh{width:100%;aspect-ratio:1;max-height:78px;background:linear-gradient(160deg,#1d3038,#16242c);
  border:1px solid var(--line);border-radius:50% 50% 46% 46%/38% 38% 62% 62%;
  transition:all .2s}
.shield:hover .sh{border-color:var(--accent);background:linear-gradient(160deg,#24404a,#1a2e36)}
.shield span{font-size:11px;color:var(--dim);font-family:Consolas,monospace}
.tbar{display:flex;align-items:center;gap:14px;margin:9px 0}
.tname{width:88px;font-size:13.5px;color:var(--text)}
.track{flex:1;height:9px;background:#0d181e;border-radius:5px;overflow:hidden}
.fill{height:100%;border-radius:5px;transition:width .4s}
.tnum{width:28px;text-align:right;font-family:Consolas,monospace;font-size:13px;color:var(--dim)}
.legend{display:flex;gap:26px;flex-wrap:wrap;font-size:13.5px;color:var(--muted)}
.prow{display:flex;align-items:center;gap:10px;margin:4px 0;font-size:13px}
.pname{width:100px;color:var(--text)}
.pbar{flex:1;height:7px;background:#0d181e;border-radius:4px;overflow:hidden}
.pfill{height:100%;background:linear-gradient(90deg,#4e7f6a,#9ed3b4);border-radius:4px}
.pnum{width:34px;text-align:right;font-family:Consolas,monospace;color:var(--accent);font-size:12.5px}
.pdur{width:34px;text-align:right;font-family:Consolas,monospace;color:var(--dim);font-size:12px}
.pesc{width:30px;text-align:right;font-family:Consolas,monospace;color:var(--amber);font-size:12px}
.dgrid{display:grid;grid-template-columns:repeat(6,1fr);gap:10px;flex:1}
.dcard{background:var(--panel);border:1px solid var(--line);border-radius:8px;padding:12px 14px;
  display:flex;flex-direction:column;justify-content:space-between;transition:all .2s}
.dcard:hover{border-color:var(--accent);transform:translateY(-2px)}
.dname{font-size:15px;color:var(--text);margin-bottom:8px}
.dmeta{display:flex;flex-direction:column;gap:3px;font-size:11.5px}
.dt{color:var(--blue)}
.dc{color:var(--dim)}
.frow{display:flex;align-items:center;gap:16px;margin:14px 0}
.fname{width:92px;font-size:14px}
.fblocks{flex:1;display:flex;gap:5px}
.fb{flex:1;height:26px;background:var(--accent);border-radius:3px}
.fnum{width:56px;text-align:right;font-family:Consolas,monospace;color:var(--dim);font-size:12.5px}
.layers{display:flex;gap:14px;flex:1}
.layer{flex:1;background:var(--panel);border:1px solid var(--line);border-radius:10px;
  padding:22px;display:flex;flex-direction:column;justify-content:center;gap:8px;
  transition:all .25s}
.layer:hover{border-color:var(--accent)}
.lnum{font-family:Consolas,monospace;font-size:38px;line-height:1;color:var(--dim)}
.l0 .lnum{color:#3a4a50}.l1 .lnum{color:#5b7a72}.l2 .lnum{color:#7aab94}.l3 .lnum{color:var(--accent)}
.lname{font-size:16px}
.ldesc{font-size:12.5px;color:var(--dim)}
.banned{color:var(--dim);font-size:13px;font-family:Consolas,monospace}
"""

html = shell("防御机制", len(screens), "\n".join(screens))
html = html.replace("</style>", EXTRA_CSS + "\nSCREEN_ICONS = " + repr(ICONS).replace("'", '"') + ";\nSCREEN_TITLES = " + repr(TITLES).replace("'", '"') + ";\n</style>")
(OUT / "defenses.html").write_text(html, encoding="utf-8")
print("wrote defenses.html", len(html))
