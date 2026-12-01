import sys, json
sys.path.insert(0, r"D:\shift-pixel\tools")
from build_design_v2 import shell, OUT
from build_pages_v3 import EXTRA

S = []
S.append("""
<section class="screen">
 <div class="head"><span class="idx">01 / 06</span><h1>技能阶梯</h1><div class="rule"></div><span class="lbl">6 项 · 5 级</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>熟练度 → 产出 / 失误</h3>
   <div class="ladder">
    <div class="rung"><div class="rname">行家</div><div class="rbar"><div class="rfill" style="width:85%"><span>1.32×</span></div></div><div class="rstat"><b>4%</b> 失误</div></div>
    <div class="rung"><div class="rname">老手</div><div class="rbar"><div class="rfill" style="width:65%"><span>1.14×</span></div></div><div class="rstat"><b>8%</b> 失误</div></div>
    <div class="rung"><div class="rname">熟手</div><div class="rbar"><div class="rfill" style="width:40%"><span>0.91×</span></div></div><div class="rstat"><b>14%</b> 失误</div></div>
    <div class="rung"><div class="rname">上手</div><div class="rbar"><div class="rfill" style="width:20%"><span>0.73×</span></div></div><div class="rstat"><b>18%</b> 失误</div></div>
    <div class="rung"><div class="rname">生手</div><div class="rbar"><div class="rfill" style="width:5%"><span>0.55×</span></div></div><div class="rstat"><b>22%</b> 失误</div></div>
   </div>
  </div>
  <div class="chart" style="height:96px">
   <h3>成长</h3>
   <div class="legend"><div>单次 +2.4 × 时长系数 × 剩余空间</div><div>6 小时不碰开始退化</div></div>
  </div>
 </div>
</section>""")

S.append("""
<section class="screen">
 <div class="head"><span class="idx">02 / 06</span><h1>排班权重</h1><div class="rule"></div><span class="lbl">五因子</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>匹配分构成</h3>
   <div class="wring">
    <div class="wpie"></div>
    <div class="wlegend">
     <div class="wlg"><div class="wsw" style="background:#9ed3b4"></div>技能<div class="wval">0.42</div></div>
     <div class="wlg"><div class="wsw" style="background:#e0bd7c"></div>目标<div class="wval">0.20</div></div>
     <div class="wlg"><div class="wsw" style="background:#7fb2c9"></div>疲劳<div class="wval">0.18</div></div>
     <div class="wlg"><div class="wsw" style="background:#b39ac9"></div>意愿<div class="wval">0.12</div></div>
     <div class="wlg"><div class="wsw" style="background:#5f7271"></div>重复<div class="wval">0.08</div></div>
    </div>
   </div>
  </div>
 </div>
</section>""")

S.append("""
<section class="screen">
 <div class="head"><span class="idx">03 / 06</span><h1>反馈</h1><div class="rule"></div><span class="lbl">四种结果</span></div>
 <div class="body">
  <div class="uigrid">
   <div class="uicard"><div class="tp">接受</div><div class="st s-ok">≥ 0.62</div></div>
   <div class="uicard"><div class="tp">讨价</div><div class="st s-half">0.45–0.62</div></div>
   <div class="uicard"><div class="tp">拒绝</div><div class="st s-data">&lt; 0.45</div></div>
   <div class="uicard"><div class="tp">强制</div><div class="st s-no">拒绝 + 强制</div></div>
  </div>
  <div class="chart" style="height:120px">
   <h3>表态</h3>
   <div class="legend"><div>「份我数得清。」</div><div>「这活我接，但下一段让我歇着。」</div><div>「我不干。你要记就记。」</div><div>「……行。」</div></div>
  </div>
 </div>
</section>""")

S.append("""
<section class="screen">
 <div class="head"><span class="idx">04 / 06</span><h1>资源</h1><div class="rule"></div><span class="lbl">变质 · 容量</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>每小时变质率</h3>
   <div class="resbars">
    <div class="resrow"><div class="resname">食材</div><div class="resbar"><div class="resfill" style="width:90%;background:#e39a86"></div></div><div class="resnum">4.5%</div></div>
    <div class="resrow"><div class="resname">即食</div><div class="resbar"><div class="resfill" style="width:40%;background:#e0bd7c"></div></div><div class="resnum">2.0%</div></div>
    <div class="resrow"><div class="resname">加工食品</div><div class="resbar"><div class="resfill" style="width:12%;background:#9ed3b4"></div></div><div class="resnum">0.6%</div></div>
    <div class="resrow"><div class="resname">零件</div><div class="resbar"><div class="resfill" style="width:1%;background:#5f7271"></div></div><div class="resnum">0%</div></div>
    <div class="resrow"><div class="resname">滤材</div><div class="resbar"><div class="resfill" style="width:1%;background:#5f7271"></div></div><div class="resnum">0%</div></div>
    <div class="resrow"><div class="resname">工具</div><div class="resbar"><div class="resfill" style="width:1%;background:#5f7271"></div></div><div class="resnum">0%</div></div>
   </div>
  </div>
  <div class="chart" style="height:96px">
   <h3>采集</h3>
   <div class="legend"><div>携带 8 kg</div><div>老的先用</div><div>路途有风险</div></div>
  </div>
 </div>
</section>""")

S.append("""
<section class="screen">
 <div class="head"><span class="idx">05 / 06</span><h1>生存</h1><div class="rule"></div><span class="lbl">健康 → 死亡</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>健康刻度</h3>
   <div style="display:flex;align-items:center;gap:0;flex:1;padding:0 10px">
    <div style="flex:1;height:34px;background:linear-gradient(90deg,#9ed3b4,#e0bd7c 55%,#e39a86 78%,#7a2e2e);border-radius:5px;position:relative">
     <div style="position:absolute;left:18%;top:-22px;font-family:Consolas;font-size:12px;color:#e39a86;transform:translateX(-50%)">18</div>
     <div style="position:absolute;left:45%;top:-22px;font-family:Consolas;font-size:12px;color:#e0bd7c;transform:translateX(-50%)">45</div>
     <div style="position:absolute;left:0%;top:44px;font-family:Consolas;font-size:12px;color:#8fa5a3">0 死亡</div>
     <div style="position:absolute;left:100%;top:44px;font-family:Consolas;font-size:12px;color:#8fa5a3;transform:translateX(-100%)">100</div>
    </div>
   </div>
   <div class="legend" style="margin-top:56px"><div>危重 ≤18</div><div>病弱 ≤45</div><div>每段 -8×缺口</div></div>
  </div>
 </div>
</section>""")

S.append("""
<section class="screen">
 <div class="head"><span class="idx">06 / 06</span><h1>PCG</h1><div class="rule"></div><span class="lbl">3–5 团</span></div>
 <div class="body">
  <div class="row">
   <div class="chart"><h3>房间</h3>
    <div class="resbars">
     <div class="resrow"><div class="resname">大</div><div class="resbar"><div class="resfill" style="width:100%;background:#9ed3b4"></div></div><div class="resnum">60–100</div></div>
     <div class="resrow"><div class="resname">中</div><div class="resbar"><div class="resfill" style="width:40%;background:#e0bd7c"></div></div><div class="resnum">25–40</div></div>
     <div class="resrow"><div class="resname">小</div><div class="resbar"><div class="resfill" style="width:18%;background:#7fb2c9"></div></div><div class="resnum">12–18</div></div>
    </div>
   </div>
   <div class="chart"><h3>验证</h3>
    <div class="legend" style="flex-direction:column;gap:12px">
     <div>200 Seed · 0 失败</div><div>双路独立 200/200</div><div>深度 3.5–6.5 m 逐房随机</div>
    </div>
   </div>
  </div>
 </div>
</section>""")

ICONS = [
 '<svg viewBox="0 0 24 24"><path d="M4 20 H20"/><path d="M6 20 V14 M10 20 V9 M14 20 V12 M18 20 V5"/></svg>',
 '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="9"/><path d="M12 3 V12 L18 15"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M4 12 H20"/><circle cx="8" cy="12" r="2"/><circle cx="16" cy="12" r="2"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M4 18 L8 10 L12 14 L16 6 L20 12"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M12 21 C12 21 4 15 4 9 A4 4 0 0 1 12 7 A4 4 0 0 1 20 9 C20 15 12 21 12 21Z"/></svg>',
 '<svg viewBox="0 0 24 24"><rect x="3" y="3" width="18" height="18" rx="2"/><path d="M3 9 H21 M9 3 V21"/></svg>',
]
TITLES = ["技能","权重","反馈","资源","生存","PCG"]

html = shell("系统与数值", len(S), "\n".join(S))
html = html.replace("</style>", EXTRA + "</style>", 1)
html = html.replace("<script>", "<script>window.__ICONS__=" + json.dumps(ICONS, ensure_ascii=False) + ";window.__TITLES__=" + json.dumps(TITLES, ensure_ascii=False) + ";\n", 1)
(OUT/"systems.html").write_text(html, encoding="utf-8")
print("systems.html", len(html))
