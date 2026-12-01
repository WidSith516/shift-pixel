import sys, json
sys.path.insert(0, r"D:\shift-pixel\tools")
from build_design_v2 import shell, OUT
from build_pages_v3 import EXTRA

S = []

# 屏 1：协作阻碍总览 — 18 种防御的信息损失条形
S.append("""
<section class="screen">
 <div class="head"><span class="idx">01 / 06</span><h1>防御怎么挡住协作</h1><div class="rule"></div><span class="lbl">18 种</span></div>
 <div class="body">
  <div class="row">
   <div class="chart" style="flex:1.3"><h3>信息损失率</h3>
    <div class="lossbars">
     <div class="lrow"><span class="ln">情感隔离</span><div class="lb"><div class="lf" style="width:90%"></div></div><span class="lv">0.50</span></div>
     <div class="lrow"><span class="ln">否认</span><div class="lb"><div class="lf" style="width:81%"></div></div><span class="lv">0.45</span></div>
     <div class="lrow"><span class="ln">反向形成</span><div class="lb"><div class="lf" style="width:72%"></div></div><span class="lv">0.40</span></div>
     <div class="lrow"><span class="ln">回避</span><div class="lb"><div class="lf" style="width:72%"></div></div><span class="lv">0.40</span></div>
     <div class="lrow"><span class="ln">理智化</span><div class="lb"><div class="lf" style="width:63%"></div></div><span class="lv">0.35</span></div>
     <div class="lrow"><span class="ln">疏离</span><div class="lb"><div class="lf" style="width:63%"></div></div><span class="lv">0.35</span></div>
     <div class="lrow"><span class="ln">被动攻击</span><div class="lb"><div class="lf" style="width:63%"></div></div><span class="lv">0.35</span></div>
     <div class="lrow"><span class="ln">幽默</span><div class="lb"><div class="lf" style="width:54%"></div></div><span class="lv">0.30</span></div>
     <div class="lrow"><span class="ln">躯体化</span><div class="lb"><div class="lf" style="width:54%"></div></div><span class="lv">0.30</span></div>
    </div>
   </div>
   <div class="chart"><h3>读法</h3>
    <div class="legend" style="flex-direction:column;gap:14px">
     <div>条形越长，他说出来的越不是他想的</div>
     <div>队友拿到的信息越少</div>
     <div>不是他撒谎，是他自己也够不着</div>
    </div>
   </div>
  </div>
 </div>
</section>""")

# 屏 2：阻碍方式 — 18 种的具体表现
S.append("""
<section class="screen">
 <div class="head"><span class="idx">02 / 06</span><h1>卡在哪</h1><div class="rule"></div><span class="lbl">18 种具体表现</span></div>
 <div class="body">
  <div class="stmatrix" style="grid-template-columns:repeat(6,1fr)">
   <div class="stcell"><div class="nm">理智化</div><div class="blk">只给分析，不给实情</div></div>
   <div class="stcell"><div class="nm">投射</div><div class="blk">把沉默读成敌意</div></div>
   <div class="stcell"><div class="nm">反向形成</div><div class="blk">过度客气，真话不说</div></div>
   <div class="stcell"><div class="nm">幽默</div><div class="blk">把严重的事说成段子</div></div>
   <div class="stcell"><div class="nm">升华</div><div class="blk">埋头做，不沟通</div></div>
   <div class="stcell"><div class="nm">否认</div><div class="blk">说没事，实际撑不住</div></div>
   <div class="stcell"><div class="nm">分裂</div><div class="blk">把队友归为不可靠</div></div>
   <div class="stcell"><div class="nm">情感隔离</div><div class="blk">语气平得像念清单</div></div>
   <div class="stcell"><div class="nm">回避</div><div class="blk">绕着走，拒绝接触</div></div>
   <div class="stcell"><div class="nm">疏离</div><div class="blk">用第三人称说自己</div></div>
   <div class="stcell"><div class="nm">检查</div><div class="blk">反复确认，拖慢</div></div>
   <div class="stcell"><div class="nm">躯体化</div><div class="blk">说身体，不说心里</div></div>
   <div class="stcell"><div class="nm">扫描</div><div class="blk">看出口，听不进话</div></div>
   <div class="stcell"><div class="nm">理想化</div><div class="blk">把队友想太好，不敢说不</div></div>
   <div class="stcell"><div class="nm">贬低</div><div class="blk">拒绝接受帮助</div></div>
   <div class="stcell"><div class="nm">全能控制</div><div class="blk">什么都自己扛</div></div>
   <div class="stcell"><div class="nm">被动攻击</div><div class="blk">答应但拖着</div></div>
   <div class="stcell"><div class="nm">向攻击者认同</div><div class="blk">用受过的规矩压人</div></div>
  </div>
 </div>
</section>""")

# 屏 3：协作计算 — 信息通道可视化
S.append("""
<section class="screen">
 <div class="head"><span class="idx">03 / 06</span><h1>怎么算</h1><div class="rule"></div><span class="lbl">四个量</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>一次协作的四个结果量</h3>
   <div class="fourgrid">
    <div class="fcard"><div class="fn">信息准确度</div><div class="fv">1 − Σ(信息损失 × 强度)</div><div class="fd">队友实际听对了多少</div></div>
    <div class="fcard"><div class="fn">误读概率</div><div class="fv">Σ(误读率 × 强度)</div><div class="fd">把对方的意思读反的可能</div></div>
    <div class="fcard"><div class="fn">额外确认轮次</div><div class="fv">Σ ceil(轮次 × 强度)</div><div class="fd">要反复问几遍才敢动</div></div>
    <div class="fcard"><div class="fn">冲突概率</div><div class="fv">Σ(冲突率 × 强度)</div><div class="fd">说不到一块去的可能</div></div>
   </div>
   <div style="margin-top:18px;color:#8fa5a3;font-size:13.5px">
    成功条件：信息准确度 > 0.55 且 冲突概率 < 0.6。不满足就要再谈一次。
   </div>
  </div>
 </div>
</section>""")

# 屏 4：实测数据
S.append("""
<section class="screen">
 <div class="head"><span class="idx">04 / 06</span><h1>实测</h1><div class="rule"></div><span class="lbl">四种情况</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>信息准确度对比</h3>
   <div class="cmpbars">
    <div class="crow"><span class="cn">无防御</span><div class="cb"><div class="cf" style="width:100%;background:#9ed3b4"></div></div><span class="cv">1.00</span></div>
    <div class="crow"><span class="cn">一方有防御</span><div class="cb"><div class="cf" style="width:72%;background:#e0bd7c"></div></div><span class="cv">0.72</span></div>
    <div class="crow"><span class="cn">有效应对后</span><div class="cb"><div class="cf" style="width:87%;background:#7fb2c9"></div></div><span class="cv">0.87</span></div>
    <div class="crow"><span class="cn">双方有防御</span><div class="cb"><div class="cf" style="width:50%;background:#e39a86"></div></div><span class="cv">0.50</span></div>
    <div class="crow"><span class="cn">无效应对后</span><div class="cb"><div class="cf" style="width:62%;background:#d4a0c0"></div></div><span class="cv">0.62</span></div>
   </div>
   <div style="margin-top:20px;color:#8fa5a3;font-size:13.5px">
    有效应对把 0.72 拉回 0.87；无效应对把它压到 0.62。应对方式是有后果的。
   </div>
  </div>
 </div>
</section>""")

# 屏 5：应对方式 — 每种防御的有效/无效
S.append("""
<section class="screen">
 <div class="head"><span class="idx">05 / 06</span><h1>怎么应对</h1><div class="rule"></div><span class="lbl">有效 / 无效</span></div>
 <div class="body">
  <div class="chart" style="flex:1;overflow:auto">
   <h3>每种防御的应对</h3>
   <table>
    <tr><th style="width:100px">防御</th><th style="width:250px">有效</th><th style="width:200px">无效（会加重）</th></tr>
    <tr><td>理智化</td><td>给具体任务 · 不问感受 · 给可核对的事实</td><td>追问你现在感觉怎样</td></tr>
    <tr><td>投射</td><td>不争辩 · 引用第三方事实 · 说「我看到的」</td><td>反驳他想多了</td></tr>
    <tr><td>反向形成</td><td>直接问他愿不愿意 · 给他拒绝的空间</td><td>夸他热心</td></tr>
    <tr><td>幽默</td><td>认真回应他的玩笑 · 单独问他 · 不跟着笑</td><td>跟着开玩笑</td></tr>
    <tr><td>升华</td><td>给他明确的交付物 · 肯定他的活</td><td>让他别做了</td></tr>
    <tr><td>否认</td><td>不点破 · 降低负荷 · 安排人陪着</td><td>当面说他有问题</td></tr>
    <tr><td>分裂</td><td>不站队 · 拆成具体行为 · 不评价人</td><td>同意他说的</td></tr>
    <tr><td>情感隔离</td><td>给具体问题 · 不要求情绪 · 用文字</td><td>要求他表达感受</td></tr>
    <tr><td>回避</td><td>不强迫面对 · 给替代路径 · 让他自己选时机</td><td>逼他去那个地方</td></tr>
    <tr><td>疏离</td><td>不拆穿 · 用具体的事把他拉回来</td><td>要求他用第一人称</td></tr>
    <tr><td>检查</td><td>给一次明确的确认 · 给书面凭据 · 不催</td><td>催他快点</td></tr>
    <tr><td>躯体化</td><td>相信他的疼 · 给实际的休息</td><td>说查不出问题</td></tr>
    <tr><td>扫描</td><td>给他靠墙的位置 · 提前告知变化</td><td>突然靠近</td></tr>
    <tr><td>理想化</td><td>让他看见对方的具体局限</td><td>跟着夸那个人</td></tr>
    <tr><td>贬低</td><td>不接他的贬低 · 只谈具体的事</td><td>跟着贬低</td></tr>
    <tr><td>全能控制</td><td>把活拆小 · 明确请他分一部分</td><td>夸他能干</td></tr>
    <tr><td>被动攻击</td><td>把任务写清楚 · 要他当场确认</td><td>相信他的「好」</td></tr>
    <tr><td>向攻击者认同</td><td>不给他对更弱者的权力 · 指出具体行为</td><td>夸他守规矩</td></tr>
   </table>
  </div>
 </div>
</section>""")

# 屏 6：理论根基
S.append("""
<section class="screen">
 <div class="head"><span class="idx">06 / 06</span><h1>为什么这样设计</h1><div class="rule"></div><span class="lbl">客体关系</span></div>
 <div class="body">
  <div class="row">
   <div class="chart"><h3>三个前提</h3>
    <div class="legend" style="flex-direction:column;gap:16px;font-size:14px">
     <div><b style="color:#9ed3b4">一</b>　防御不是在防御"情绪"，是在防御"关系"</div>
     <div><b style="color:#9ed3b4">二</b>　同一种行为，在不同关系里意义不同</div>
     <div><b style="color:#9ed3b4">三</b>　防御有代价，代价落在具体的人身上</div>
    </div>
   </div>
   <div class="chart"><h3>因此</h3>
    <div class="legend" style="flex-direction:column;gap:12px;color:#8fa5a3;font-size:13.5px">
     <div>不写诊断名，因为诊断不解释关系</div>
     <div>只写行为频率，因为行为可观察</div>
     <div>给应对方式，因为关系可以改变</div>
     <div>不做全知视角，因为没有人站在关系外面</div>
    </div>
   </div>
  </div>
 </div>
</section>""")

COOP_CSS = """
.lossbars{display:flex;flex-direction:column;gap:7px;flex:1;justify-content:center}
.lrow{display:flex;align-items:center;gap:10px;font-size:13px}
.ln{width:78px;color:var(--text)}
.lb{flex:1;height:11px;background:#0d181e;border-radius:3px;overflow:hidden}
.lf{height:100%;background:linear-gradient(90deg,#8a4a3c,#e39a86);border-radius:3px}
.lv{width:34px;text-align:right;font-family:Consolas,monospace;font-size:12px;color:var(--dim)}
.blk{font-size:11.5px;color:var(--amber);line-height:1.5}
.fourgrid{display:grid;grid-template-columns:repeat(4,1fr);gap:14px;flex:1}
.fcard{background:var(--panel2);border:1px solid var(--line);border-radius:9px;padding:16px;display:flex;flex-direction:column;gap:9px;justify-content:center}
.fn{font-size:15px;color:var(--accent)}
.fv{font-family:Consolas,monospace;font-size:12.5px;color:var(--amber);line-height:1.6}
.fd{font-size:12px;color:var(--dim)}
.cmpbars{display:flex;flex-direction:column;gap:14px;flex:1;justify-content:center}
.crow{display:flex;align-items:center;gap:14px;font-size:14px}
.cn{width:110px;color:var(--text)}
.cb{flex:1;height:22px;background:#0d181e;border-radius:4px;overflow:hidden}
.cf{height:100%;border-radius:4px}
.cv{width:46px;text-align:right;font-family:Consolas,monospace;font-size:13px;color:var(--accent)}
"""

ICONS = [
 '<svg viewBox="0 0 24 24"><path d="M4 12 H9 M15 12 H20"/><circle cx="12" cy="12" r="3"/></svg>',
 '<svg viewBox="0 0 24 24"><rect x="3" y="3" width="7" height="7"/><rect x="14" y="3" width="7" height="7"/><rect x="3" y="14" width="7" height="7"/><rect x="14" y="14" width="7" height="7"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M4 6 H20 M4 12 H20 M4 18 H20"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M4 20 H20"/><path d="M6 20 V14 M10 20 V9 M14 20 V12 M18 20 V5"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M9 12 L11 14 L15 10"/><circle cx="12" cy="12" r="9"/></svg>',
 '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="9"/><path d="M12 8 V13 M12 16 V17"/></svg>',
]
TITLES = ["信息损失","卡在哪","怎么算","实测","应对","理论"]

html = shell("协作阻碍", len(S), "\n".join(S))
html = html.replace("</style>", EXTRA + COOP_CSS + "</style>", 1)
html = html.replace("<script>", "<script>window.__ICONS__=" + json.dumps(ICONS, ensure_ascii=False) + ";window.__TITLES__=" + json.dumps(TITLES, ensure_ascii=False) + ";\n", 1)
html = html.replace("<style>", "<style>\n@font-face{font-family:'SHIFT-CJK';src:url('font.ttf') format('truetype');font-display:swap}\n", 1)
html = html.replace('"Microsoft YaHei UI","Microsoft YaHei",sans-serif', '"SHIFT-CJK","Microsoft YaHei UI","Microsoft YaHei",sans-serif')
(OUT/"cooperation.html").write_text(html, encoding="utf-8")
print("cooperation.html", len(html))
