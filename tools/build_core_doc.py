import sys, json
sys.path.insert(0, r"D:\shift-pixel\tools")
from build_design_v2 import shell, OUT
from build_pages_v3 import EXTRA

S = []

# 屏 1：一页纸
S.append("""
<section class="screen">
 <div class="head"><span class="idx">01 / 08</span><h1>一页纸</h1><div class="rule"></div><span class="lbl">SHIFT</span></div>
 <div class="body">
  <div class="hc">
   <div class="hc-row"><span class="hc-k">你是谁</span><span class="hc-v">一栋旧楼里的现场巡视者。你走路，你看见，你决定。</span></div>
   <div class="hc-row"><span class="hc-k">你做什么</span><span class="hc-v">在有限的时间里走完该走的地方，处理同时冒出来的事，但只能处理一件。</span></div>
   <div class="hc-row"><span class="hc-k">为什么在乎</span><span class="hc-v">楼里的人会因为你没看到、没处理、选错了而真的变差。</span></div>
   <div class="hc-row"><span class="hc-k">一局长什么样</span><span class="hc-v">30–45 分钟，一整班。你会漏掉一些事，也会做错一些判断。</span></div>
   <div class="hc-row"><span class="hc-k">核心张力</span><span class="hc-v">人 > 时间 > 资源。你永远来不及，而且人不会按你想的配合。</span></div>
  </div>
  <div class="chart" style="height:110px">
   <h3>不是</h3>
   <div class="legend" style="color:#e39a86"><div>不是资源管理游戏</div><div>不是道德选择游戏</div><div>不是恐怖游戏</div><div>不是模拟经营</div></div>
  </div>
 </div>
</section>""")

# 屏 2：三层循环
S.append("""
<section class="screen">
 <div class="head"><span class="idx">02 / 08</span><h1>三层循环</h1><div class="rule"></div><span class="lbl">秒 / 分 / 局</span></div>
 <div class="body">
  <div class="layers3">
   <div class="lay lay1">
    <div class="lay-h">秒级</div>
    <div class="lay-t">走 · 看 · 听</div>
    <div class="lay-d">你在一段走廊里走。每个房间有一个状态：谁在里面、气氛如何、有没有声音。你不能同时看两个地方。</div>
    <div class="lay-f">反馈：脚步声、门开关、远处的人声</div>
   </div>
   <div class="lay lay2">
    <div class="lay-h">分钟级</div>
    <div class="lay-t">事件 · 选择 · 后果</div>
    <div class="lay-d">同时冒出 2–4 件事。你只能去一件。其余的按默认规则走——通常是变差。</div>
    <div class="lay-f">反馈：事件卡片、人物表情、关系数值变化</div>
   </div>
   <div class="lay lay3">
    <div class="lay-h">局级</div>
    <div class="lay-t">班次 · 交接 · 判定</div>
    <div class="lay-d">一整班结束，你交出账、人、记录。有些东西补不回来了。</div>
    <div class="lay-f">反馈：三段带署名的结论</div>
   </div>
  </div>
 </div>
</section>""")

# 屏 3：现场巡视
S.append("""
<section class="screen">
 <div class="head"><span class="idx">03 / 08</span><h1>现场巡视</h1><div class="rule"></div><span class="lbl">走路是核心动词</span></div>
 <div class="body">
  <div class="row">
   <div class="chart" style="flex:1.4"><h3>你能看到什么</h3>
    <div class="vision">
     <div class="vis-room seen"><div class="vr-n">你在的房间</div><div class="vr-s">全细节：人、动作、东西</div></div>
     <div class="vis-room near"><div class="vr-n">隔壁</div><div class="vr-s">能听到声音，看不到人</div></div>
     <div class="vis-room far"><div class="vr-n">同一层远端</div><div class="vr-s">只有对讲/报告</div></div>
     <div class="vis-room none"><div class="vr-n">另一层</div><div class="vr-s">什么都不知道</div></div>
    </div>
   </div>
   <div class="chart"><h3>为什么这样设计</h3>
    <div class="legend" style="flex-direction:column;gap:12px;font-size:13.5px">
     <div>如果什么都能看到，就没有取舍</div>
     <div>如果什么都看不到，就变成盲猜</div>
     <div>走路的成本 = 选择的成本</div>
     <div style="color:#9ed3b4;margin-top:10px"><b>你看不到的地方，事照样在发生</b></div>
    </div>
   </div>
  </div>
 </div>
</section>""")

# 屏 4：多事件
S.append("""
<section class="screen">
 <div class="head"><span class="idx">04 / 08</span><h1>多事件</h1><div class="rule"></div><span class="lbl">只能选一个</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>同一时刻，三件事</h3>
   <div class="evrow">
    <div class="evcard hot"><div class="ev-t">有人挡了路</div><div class="ev-d">餐厨，两个人都不说话</div><div class="ev-m">张力 0.82</div></div>
    <div class="evcard warm"><div class="ev-t">读错了意思</div><div class="ev-d">走廊，一句话被听成另一句</div><div class="ev-m">张力 0.61</div></div>
    <div class="evcard cool"><div class="ev-t">绕着走</div><div class="ev-d">档案室门口，转身走了</div><div class="ev-m">张力 0.34</div></div>
   </div>
   <div class="legend" style="margin-top:20px;color:#8fa5a3">
    <div>你去了餐厨，走廊那件按默认规则走（恶化）</div>
    <div>你去了走廊，餐厨那件没人管（恶化）</div>
    <div>你都没去，三件都恶化</div>
   </div>
   <div style="margin-top:14px;color:#e39a86;font-size:13.5px">
    没有倒计时，但每件事每 tick 恶化 3%。5 tick 后自动按最坏方向解决。
   </div>
  </div>
 </div>
</section>""")

# 屏 5：涌现底座
S.append("""
<section class="screen">
 <div class="head"><span class="idx">05 / 08</span><h1>事件从哪来</h1><div class="rule"></div><span class="lbl">三因子</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>张力 = 需求缺口 × 关系张力 × 位置邻近</h3>
   <div class="formula">
    <div class="fbox"><div class="fname">需求缺口</div><div class="fdesc">食物/水/休息/被认可/被接触/安全</div><div class="fval">0–1</div></div>
    <div class="fop">×</div>
    <div class="fbox"><div class="fname">关系张力</div><div class="fdesc">关系值越低越高，防御会放大</div><div class="fval">0–1.5</div></div>
    <div class="fop">×</div>
    <div class="fbox"><div class="fname">位置邻近</div><div class="fdesc">同房 1.0 / 相邻 0.4 / 同层 0.1 / 异层 0</div><div class="fval">0–1</div></div>
   </div>
   <div class="legend" style="margin-top:24px;color:#8fa5a3">
    <div>三者缺一，事件不成立</div>
    <div>需求大但两人不在同一空间 → 不会发生</div>
    <div>两人贴在一起但关系好 → 不会发生</div>
   </div>
  </div>
 </div>
</section>""")

# 屏 6：障碍 × 防御
S.append("""
<section class="screen">
 <div class="head"><span class="idx">06 / 08</span><h1>两层</h1><div class="rule"></div><span class="lbl">障碍 / 防御</span></div>
 <div class="body">
  <div class="row">
   <div class="chart"><h3>障碍层：他怎么了</h3>
    <div class="legend" style="flex-direction:column;gap:10px;font-size:13.5px">
     <div>持续的状态，不会因为一次对话消失</div>
     <div>决定防御的默认强度（+0.20 到 +0.45）</div>
     <div>决定社交倾向（靠近 / 退开）</div>
     <div style="color:#d9b983;margin-top:8px">8 种：警觉 / 解离 / 麻木 / 侵入 / 检查 / 回避 / 失调 / 躯体</div>
    </div>
   </div>
   <div class="chart"><h3>防御层：他此刻在做什么</h3>
    <div class="legend" style="flex-direction:column;gap:10px;font-size:13.5px">
     <div>可变的应对，会随情境触发与消退</div>
     <div>决定具体行为（说什么、做什么）</div>
     <div>决定协作阻碍（信息损失多少）</div>
     <div style="color:#d9b983;margin-top:8px">18 种：理智化 / 投射 / 反向形成 / 幽默 / 升华 …</div>
    </div>
   </div>
  </div>
  <div class="chart" style="height:90px">
   <h3>平行两层</h3>
   <div class="legend" style="color:#9ed3b4"><div>障碍不决定「有哪些防御」，只决定「防御有多强」</div><div>两层独立评分，互相影响强度</div></div>
  </div>
 </div>
</section>""")

# 屏 7：NPC 社交
S.append("""
<section class="screen">
 <div class="head"><span class="idx">07 / 08</span><h1>NPC 社交</h1><div class="rule"></div><span class="lbl">他们自己会动</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>每个 tick，同房的人可能互动</h3>
   <table>
    <tr><th>互动</th><th>触发条件</th><th>关系变化</th><th>你看得到吗</th></tr>
    <tr><td>聊天</td><td>关系 ≥ 65，35% 概率</td><td>+3</td><td>走到那才看得到</td></tr>
    <tr><td>冲突</td><td>关系 ≤ 35，30% 概率</td><td>−5</td><td>能听到声音</td></tr>
    <tr><td>回避</td><td>12% 概率</td><td>−1.5</td><td>看不到</td></tr>
   </table>
   <div style="margin-top:20px">
    <h3 style="font-size:13px;color:#5f7271;letter-spacing:1.5px;margin-bottom:12px">障碍之间</h3>
    <div class="dyn">
     <div class="dcard2"><b>同类</b><span>互相理解，也可能一起沉下去</span></div>
     <div class="dcard2"><b>互补</b><span>一个靠近一个退开，形成奇怪平衡</span></div>
     <div class="dcard2"><b>碰撞</b><span>两个都想被接住，都接不住对方</span></div>
     <div class="dcard2"><b>平行</b><span>各自退开，互不打扰也互不相助</span></div>
    </div>
   </div>
  </div>
 </div>
</section>""")

# 屏 8：一局内容量
S.append("""
<section class="screen">
 <div class="head"><span class="idx">08 / 08</span><h1>内容量</h1><div class="rule"></div><span class="lbl">一局</span></div>
 <div class="body">
  <div class="grid4">
   <div class="kpi2"><b>30–45</b><span>分钟一局</span></div>
   <div class="kpi2"><b>8</b><span>名居民</span></div>
   <div class="kpi2"><b>20+</b><span>个房间</span></div>
   <div class="kpi2"><b>2</b><span>层楼</span></div>
  </div>
  <div class="chart" style="flex:1;margin-top:16px">
   <h3>一局会发生什么</h3>
   <div class="resbars">
    <div class="resrow"><div class="resname">事件</div><div class="resbar"><div class="resfill" style="width:80%;background:#9ed3b4"></div></div><div class="resnum">~40 个</div></div>
    <div class="resrow"><div class="resname">你可处理</div><div class="resbar"><div class="resfill" style="width:30%;background:#e0bd7c"></div></div><div class="resnum">~15 个</div></div>
    <div class="resrow"><div class="resname">你会漏掉</div><div class="resbar"><div class="resfill" style="width:60%;background:#e39a86"></div></div><div class="resnum">~25 个</div></div>
    <div class="resrow"><div class="resname">社交事件</div><div class="resbar"><div class="resfill" style="width:50%;background:#7fb2c9"></div></div><div class="resnum">~20 次</div></div>
   </div>
   <div style="margin-top:18px;color:#8fa5a3;font-size:13.5px">
    你只能处理 40%，剩下 60% 会自己走。这是设计意图，不是 bug。
   </div>
  </div>
 </div>
</section>""")

CSS = """
.hc{display:flex;flex-direction:column;gap:0;flex:1;justify-content:center}
.hc-row{display:flex;gap:24px;padding:16px 20px;border-bottom:1px solid #1b2b32;align-items:baseline}
.hc-row:last-child{border-bottom:none}
.hc-k{width:110px;color:var(--dim);font-size:13px;flex-shrink:0}
.hc-v{font-size:15.5px;color:var(--text);line-height:1.8}
.layers3{display:flex;gap:16px;flex:1}
.lay{flex:1;background:var(--panel);border:1px solid var(--line);border-radius:10px;padding:22px;display:flex;flex-direction:column;gap:10px;justify-content:center}
.lay1{border-left:4px solid #7fb2c9}.lay2{border-left:4px solid #e0bd7c}.lay3{border-left:4px solid #9ed3b4}
.lay-h{font-family:Consolas;font-size:11px;color:var(--dim);letter-spacing:2px}
.lay-t{font-size:17px;color:var(--accent)}
.lay-d{font-size:13px;color:#8fa5a3;line-height:1.8}
.lay-f{font-size:11.5px;color:#5f7271;margin-top:6px}
.vision{display:flex;flex-direction:column;gap:10px;flex:1;justify-content:center}
.vis-room{padding:14px 18px;border-radius:8px;border:1px solid var(--line)}
.vis-room.seen{background:#1a3028;border-color:#3d6b58}
.vis-room.near{background:#2a2618;border-color:#5c502f}
.vis-room.far{background:#241f1c;border-color:#4a3a30}
.vis-room.none{background:#161616;border-color:#2a2a2a;opacity:.6}
.vr-n{font-size:14px;color:var(--text);margin-bottom:4px}
.vr-s{font-size:12px;color:var(--dim)}
.evrow{display:flex;gap:14px;flex:1;align-items:center}
.evcard{flex:1;padding:20px;border-radius:10px;border:1px solid var(--line);display:flex;flex-direction:column;gap:8px}
.evcard.hot{background:#2a1818;border-color:#7a3a30}
.evcard.warm{background:#2a2618;border-color:#5c502f}
.evcard.cool{background:#182228;border-color:#2a4048}
.ev-t{font-size:15px;color:var(--text)}
.ev-d{font-size:12.5px;color:#8fa5a3}
.ev-m{font-family:Consolas;font-size:12px;color:var(--amber);margin-top:6px}
.formula{display:flex;align-items:center;gap:16px;flex:1;justify-content:center}
.fbox{flex:1;background:var(--panel2);border:1px solid var(--line);border-radius:10px;padding:20px;text-align:center;max-width:240px}
.fname{font-size:15px;color:var(--accent);margin-bottom:8px}
.fdesc{font-size:12px;color:var(--dim);line-height:1.7}
.fval{font-family:Consolas;font-size:13px;color:var(--amber);margin-top:10px}
.fop{font-size:26px;color:var(--dim);font-family:Consolas}
.dyn{display:grid;grid-template-columns:repeat(4,1fr);gap:12px}
.dcard2{background:var(--panel2);border:1px solid var(--line);border-radius:8px;padding:14px}
.dcard2 b{display:block;color:var(--accent);font-size:14px;margin-bottom:6px}
.dcard2 span{font-size:12px;color:var(--dim);line-height:1.7}
.grid4{display:grid;grid-template-columns:repeat(4,1fr);gap:14px}
.kpi2{background:var(--panel);border:1px solid var(--line);border-radius:9px;padding:18px;text-align:center}
.kpi2 b{display:block;font-family:Consolas;font-size:28px;color:var(--accent);margin-bottom:6px}
.kpi2 span{font-size:12.5px;color:var(--dim)}
"""

ICONS = [
 '<svg viewBox="0 0 24 24"><path d="M4 6 H20 M4 12 H20 M4 18 H14"/></svg>',
 '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="3"/><circle cx="12" cy="12" r="9"/></svg>',
 '<svg viewBox="0 0 24 24"><circle cx="12" cy="8" r="4"/><path d="M4 21 C4 16 8 14 12 14"/></svg>',
 '<svg viewBox="0 0 24 24"><rect x="3" y="6" width="5" height="12"/><rect x="10" y="6" width="5" height="12"/><rect x="17" y="6" width="5" height="12"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M4 12 H9 M15 12 H20"/><circle cx="12" cy="12" r="3"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M12 3 L20 7 V13 C20 17 16 20 12 21 C8 20 4 17 4 13 V7 Z"/></svg>',
 '<svg viewBox="0 0 24 24"><circle cx="8" cy="12" r="3"/><circle cx="16" cy="12" r="3"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M4 20 H20"/><path d="M6 20 V14 M10 20 V9 M14 20 V12 M18 20 V5"/></svg>',
]
TITLES = ["一页纸","三层循环","巡视","多事件","涌现","两层","社交","内容量"]

html = shell("核心策划案", len(S), "\n".join(S))
html = html.replace("</style>", EXTRA + CSS + "</style>", 1)
html = html.replace("<script>", "<script>window.__ICONS__=" + json.dumps(ICONS, ensure_ascii=False) + ";window.__TITLES__=" + json.dumps(TITLES, ensure_ascii=False) + ";\n", 1)
html = html.replace("<style>", "<style>\n@font-face{font-family:'SHIFT-CJK';src:url('font.ttf') format('truetype');font-display:swap}\n", 1)
html = html.replace('"Microsoft YaHei UI","Microsoft YaHei",sans-serif', '"SHIFT-CJK","Microsoft YaHei UI","Microsoft YaHei",sans-serif')
(OUT/"core.html").write_text(html, encoding="utf-8")
print("core.html", len(html))
