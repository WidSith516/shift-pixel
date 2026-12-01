import sys, json
sys.path.insert(0, r"D:\shift-pixel\tools")
from build_design_v2 import shell, OUT
from build_pages_v3 import EXTRA

S = []

# 屏 1：三链路总览 — 咬合关系图
S.append("""
<section class="screen">
 <div class="head"><span class="idx">01 / 07</span><h1>三条链路</h1><div class="rule"></div><span class="lbl">咬合</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>经济 → 生存 → 防御 → 协作 → 产出 → 经济</h3>
   <div class="loopmap">
    <div class="lnode" style="left:6%;top:18%"><b>经济</b><span>库存 / 消耗</span></div>
    <div class="larrow" style="left:22%;top:24%">→</div>
    <div class="lnode" style="left:32%;top:18%"><b>生存</b><span>四层需求</span></div>
    <div class="larrow" style="left:48%;top:24%">→</div>
    <div class="lnode" style="left:58%;top:18%"><b>防御</b><span>强度上升</span></div>
    <div class="lnode" style="left:58%;top:64%"><b>协作</b><span>信息损失</span></div>
    <div class="larrow down" style="left:63%;top:44%">↓</div>
    <div class="larrow" style="left:44%;top:70%">←</div>
    <div class="lnode" style="left:32%;top:64%"><b>产出</b><span>下降</span></div>
    <div class="larrow up" style="left:23%;top:44%">↑</div>
    <div class="lnode" style="left:6%;top:64%"><b>更差</b><span>库存减少</span></div>
   </div>
  </div>
  <div class="chart" style="height:100px">
   <h3>读法</h3>
   <div class="legend"><div>这是一个负反馈环</div><div>不干预会自己转下去</div><div>有效应对是唯一刹车</div></div>
  </div>
 </div>
</section>""")

# 屏 2：经济 — 加工链
S.append("""
<section class="screen">
 <div class="head"><span class="idx">02 / 07</span><h1>经济</h1><div class="rule"></div><span class="lbl">加工链</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>四条配方</h3>
   <div class="recipegrid">
    <div class="rcard">
     <div class="rname">做一顿饭</div>
     <div class="rio"><span class="rin">食材 ×2</span><span class="rar">→</span><span class="rout">加工食品 ×3</span></div>
     <div class="rmeta">1.0 小时 · 配给 20 · 生手会做坏</div>
    </div>
    <div class="rcard">
     <div class="rname">净水</div>
     <div class="rio"><span class="rin">滤材 ×1</span><span class="rar">→</span><span class="rout">水 ×4</span></div>
     <div class="rmeta">0.5 小时 · 供水 15 · 滤材断水断</div>
    </div>
    <div class="rcard">
     <div class="rname">修工具</div>
     <div class="rio"><span class="rin">零件 ×2</span><span class="rar">→</span><span class="rout">工具 ×1</span></div>
     <div class="rmeta">1.5 小时 · 维护 30</div>
    </div>
    <div class="rcard">
     <div class="rname">做滤材</div>
     <div class="rio"><span class="rin">零件 ×1 + 食材 ×1</span><span class="rar">→</span><span class="rout">滤材 ×2</span></div>
     <div class="rmeta">2.0 小时 · 维护 45 · 只有老手稳定</div>
    </div>
   </div>
  </div>
  <div class="chart" style="height:120px">
   <h3>消耗</h3>
   <div class="legend"><div>每人每段：食物 1</div><div>水 1</div><div>滤材 0.15</div></div>
  </div>
 </div>
</section>""")

# 屏 3：经济 — 跑道
S.append("""
<section class="screen">
 <div class="head"><span class="idx">03 / 07</span><h1>跑道</h1><div class="rule"></div><span class="lbl">还能撑几段</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>8 人配置下的库存跑道</h3>
   <div class="runway">
    <div class="rwrow"><span class="rwn">食物 24</span><div class="rwb"><div class="rwf" style="width:30%;background:#9ed3b4"></div></div><span class="rwv">3 段</span></div>
    <div class="rwrow"><span class="rwn">水 16</span><div class="rwb"><div class="rwf" style="width:20%;background:#7fb2c9"></div></div><span class="rwv">2 段</span></div>
    <div class="rwrow"><span class="rwn">滤材 4</span><div class="rwb"><div class="rwf" style="width:33%;background:#e0bd7c"></div></div><span class="rwv">3 段</span></div>
    <div class="rwrow"><span class="rwn">零件 20</span><div class="rwb"><div class="rwf" style="width:100%;background:#b39ac9"></div></div><span class="rwv">∞</span></div>
   </div>
   <div style="margin-top:18px;color:#8fa5a3;font-size:13.5px">
    跑道不是抽象指标：它告诉你还有几段可以犯错。
   </div>
  </div>
 </div>
</section>""")

# 屏 4：生存 — 四层需求
S.append("""
<section class="screen">
 <div class="head"><span class="idx">04 / 07</span><h1>生存</h1><div class="rule"></div><span class="lbl">四层需求</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>需求层级与剥夺后果</h3>
   <div class="tiers">
    <div class="tier t1"><div class="tn">生理</div><div class="tw">权重 1.0</div><div class="te">健康和体力直接下降</div></div>
    <div class="tier t2"><div class="tn">休息</div><div class="tw">权重 0.8</div><div class="te">疲劳累积，失误率上升</div></div>
    <div class="tier t3"><div class="tn">安全</div><div class="tw">权重 0.6</div><div class="te">防御强度上升，协作变差</div></div>
    <div class="tier t4"><div class="tn">社交</div><div class="tw">权重 0.5</div><div class="te">孤立感累积，信任下降</div></div>
   </div>
  </div>
  <div class="chart" style="height:100px">
   <h3>关键</h3>
   <div class="legend" style="color:#e39a86"><div>需求不满足 → 防御强度上升 → 协作变差</div><div>这是三条链路咬合的地方</div></div>
  </div>
 </div>
</section>""")

# 屏 5：经营 — KPI
S.append("""
<section class="screen">
 <div class="head"><span class="idx">05 / 07</span><h1>经营</h1><div class="rule"></div><span class="lbl">五个 KPI</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>班次评估</h3>
   <table>
    <tr><th>KPI</th><th>目标</th><th>权重</th><th>为什么是它</th></tr>
    <tr><td>存活率</td><td>75%</td><td>0.30</td><td>不是要求不死人，是不要求全死</td></tr>
    <tr><td>库存健康</td><td>50%</td><td>0.25</td><td>不是越多越好，是不断供</td></tr>
    <tr><td>产出完成</td><td>70%</td><td>0.20</td><td>活要干出来，不是干过</td></tr>
    <tr><td>协作质量</td><td>60%</td><td>0.15</td><td>能一起干活，不是各自扛</td></tr>
    <tr><td>账目可追溯</td><td>90%</td><td>0.10</td><td>东西去哪了要说得清</td></tr>
   </table>
   <div style="margin-top:20px;color:#8fa5a3;font-size:13.5px">
    评级：≥0.95 达标 / ≥0.75 勉强 / ≥0.55 吃紧 / 其他 失守
   </div>
  </div>
 </div>
</section>""")

# 屏 6：实测对比
S.append("""
<section class="screen">
 <div class="head"><span class="idx">06 / 07</span><h1>实测</h1><div class="rule"></div><span class="lbl">好 vs 坏</span></div>
 <div class="body">
  <div class="row">
   <div class="chart"><h3>好状态</h3>
    <div class="legend" style="flex-direction:column;gap:14px">
     <div>库存 40 / 40 / 滤材 10</div>
     <div>协作质量 <b style="color:#9ed3b4">0.82</b></div>
     <div>产出 <b style="color:#9ed3b4">0.72</b></div>
     <div>评级 <b style="color:#9ed3b4">达标</b></div>
    </div>
   </div>
   <div class="chart"><h3>坏状态</h3>
    <div class="legend" style="flex-direction:column;gap:14px">
     <div>库存 2 / 1 / 滤材 0</div>
     <div>协作质量 <b style="color:#e39a86">0.22</b></div>
     <div>产出 <b style="color:#e39a86">0.21</b></div>
     <div>评级 <b style="color:#e39a86">失守</b></div>
    </div>
   </div>
  </div>
  <div class="chart" style="height:150px">
   <h3>坏状态下的恶化信号</h3>
   <div class="legend" style="flex-direction:column;gap:7px;color:#e39a86;font-size:13px">
    <div>库存短缺 15 单位 → 生存压力上升</div>
    <div>需求满足 7% → 防御强度 +100%</div>
    <div>协作效率 22% → 产出受限</div>
    <div>产出 21% → 下段库存更差</div>
   </div>
  </div>
 </div>
</section>""")

# 屏 7：理论与用词
S.append("""
<section class="screen">
 <div class="head"><span class="idx">07 / 07</span><h1>用词</h1><div class="rule"></div><span class="lbl">具体化</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>不说笼统词，说具体行为</h3>
   <table>
    <tr><th style="width:130px">笼统说法</th><th>具体说法</th></tr>
    <tr><td>协作</td><td>两个人把同一件事的信息对齐，并各自完成自己那段</td></tr>
    <tr><td>沟通</td><td>他说出来的和他想的是否一致；对方听到的是否是他说的</td></tr>
    <tr><td>管理</td><td>安排谁做什么、给多少、什么时候要</td></tr>
    <tr><td>精神状态不好</td><td>同一种行为出现了几次、持续几段、强度多少</td></tr>
    <tr><td>防御机制</td><td>他为了保护某段关系，不让自己知道某件事</td></tr>
    <tr><td>制度压力</td><td>具体是哪条规则、谁签的字、卡住了谁</td></tr>
   </table>
  </div>
 </div>
</section>""")

ESM_CSS = """
.loopmap{position:relative;flex:1;min-height:300px}
.lnode{position:absolute;width:130px;padding:14px 12px;background:var(--panel2);border:1px solid var(--line);border-radius:9px;text-align:center}
.lnode b{display:block;font-size:15px;color:var(--accent);margin-bottom:4px}
.lnode span{font-size:11.5px;color:var(--dim)}
.larrow{position:absolute;font-size:22px;color:var(--dim);font-family:Consolas}
.larrow.down,.larrow.up{font-size:24px}
.recipegrid{display:grid;grid-template-columns:repeat(2,1fr);gap:14px;flex:1}
.rcard{background:var(--panel2);border:1px solid var(--line);border-radius:9px;padding:16px;display:flex;flex-direction:column;gap:10px;justify-content:center}
.rname{font-size:15px;color:var(--accent)}
.rio{display:flex;align-items:center;gap:10px;font-family:Consolas,monospace;font-size:12.5px;flex-wrap:wrap}
.rin{color:#e39a86}.rar{color:var(--dim)}.rout{color:#9ed3b4}
.rmeta{font-size:11.5px;color:var(--dim)}
.runway{display:flex;flex-direction:column;gap:14px;flex:1;justify-content:center}
.rwrow{display:flex;align-items:center;gap:14px}
.rwn{width:110px;font-size:13.5px}
.rwb{flex:1;height:18px;background:#0d181e;border-radius:4px;overflow:hidden}
.rwf{height:100%;border-radius:4px}
.rwv{width:56px;text-align:right;font-family:Consolas,monospace;font-size:13px;color:var(--accent)}
.tiers{display:flex;flex-direction:column;gap:12px;flex:1;justify-content:center}
.tier{display:flex;align-items:center;gap:16px;padding:14px 18px;background:var(--panel2);border:1px solid var(--line);border-radius:9px;border-left-width:4px}
.t1{border-left-color:#e39a86}.t2{border-left-color:#e0bd7c}.t3{border-left-color:#7fb2c9}.t4{border-left-color:#b39ac9}
.tn{width:56px;font-size:15px}
.tw{width:80px;font-family:Consolas;font-size:12px;color:var(--dim)}
.te{flex:1;font-size:13px;color:#8fa5a3}
"""

ICONS = [
 '<svg viewBox="0 0 24 24"><path d="M4 12 A8 8 0 1 1 12 20"/><path d="M12 20 L8 16 M12 20 L8 24"/></svg>',
 '<svg viewBox="0 0 24 24"><rect x="3" y="6" width="7" height="12"/><path d="M10 12 H14"/><rect x="14" y="6" width="7" height="12"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M4 20 H20"/><path d="M6 20 V14 M10 20 V9 M14 20 V12 M18 20 V5"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M12 21 C12 21 4 15 4 9 A4 4 0 0 1 12 7 A4 4 0 0 1 20 9 C20 15 12 21 12 21Z"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M9 12 L11 14 L15 10"/><circle cx="12" cy="12" r="9"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M4 6 H20 M4 12 H20 M4 18 H14"/></svg>',
 '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="9"/><path d="M12 8 V13 M12 16 V17"/></svg>',
]
TITLES = ["三链路","经济","跑道","生存","经营","实测","用词"]

html = shell("经济·生存·经营", len(S), "\n".join(S))
html = html.replace("</style>", EXTRA + ESM_CSS + "</style>", 1)
html = html.replace("<script>", "<script>window.__ICONS__=" + json.dumps(ICONS, ensure_ascii=False) + ";window.__TITLES__=" + json.dumps(TITLES, ensure_ascii=False) + ";\n", 1)
html = html.replace("<style>", "<style>\n@font-face{font-family:'SHIFT-CJK';src:url('font.ttf') format('truetype');font-display:swap}\n", 1)
html = html.replace('"Microsoft YaHei UI","Microsoft YaHei",sans-serif', '"SHIFT-CJK","Microsoft YaHei UI","Microsoft YaHei",sans-serif')
(OUT/"economy.html").write_text(html, encoding="utf-8")
print("economy.html", len(html))
