"""
SHIFT 分页文档生成器 v3：策划案 / 系统 / 流程 / 状态。
所有页面：单屏分页 + 图形导航 + 图表优先。
"""
import sys
import json
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from build_design_v2 import shell, OUT, BASE_CSS

EXTRA = """
.matrix{display:grid;grid-template-columns:repeat(6,1fr);gap:12px;flex:1}
.shield{display:flex;flex-direction:column;align-items:center;gap:6px}
.sh{width:100%;aspect-ratio:1;max-height:78px;background:linear-gradient(160deg,#1d3038,#16242c);
  border:1px solid var(--line);border-radius:50% 50% 46% 46%/38% 38% 62% 62%;transition:all .2s}
.shield:hover .sh{border-color:var(--accent);background:linear-gradient(160deg,#24404a,#1a2e36)}
.shield span{font-size:11px;color:var(--dim);font-family:Consolas,monospace}
.tbar{display:flex;align-items:center;gap:14px;margin:9px 0}
.tname{width:88px;font-size:13.5px}
.track{flex:1;height:9px;background:#0d181e;border-radius:5px;overflow:hidden}
.fill{height:100%;border-radius:5px}
.tnum{width:28px;text-align:right;font-family:Consolas,monospace;font-size:13px;color:var(--dim)}
.legend{display:flex;gap:26px;flex-wrap:wrap;font-size:13.5px;color:var(--muted)}
.prow{display:flex;align-items:center;gap:10px;margin:4px 0;font-size:13px}
.pname{width:100px}
.pbar{flex:1;height:7px;background:#0d181e;border-radius:4px;overflow:hidden}
.pfill{height:100%;background:linear-gradient(90deg,#4e7f6a,#9ed3b4);border-radius:4px}
.pnum{width:34px;text-align:right;font-family:Consolas,monospace;color:var(--accent);font-size:12.5px}
.pdur{width:34px;text-align:right;font-family:Consolas,monospace;color:var(--dim);font-size:12px}
.pesc{width:30px;text-align:right;font-family:Consolas,monospace;color:var(--amber);font-size:12px}
.dgrid{display:grid;grid-template-columns:repeat(6,1fr);gap:10px;flex:1}
.dcard{background:var(--panel);border:1px solid var(--line);border-radius:8px;padding:12px 14px;
  display:flex;flex-direction:column;justify-content:space-between;transition:all .2s}
.dcard:hover{border-color:var(--accent);transform:translateY(-2px)}
.dname{font-size:15px;margin-bottom:8px}
.dmeta{display:flex;flex-direction:column;gap:3px;font-size:11.5px}
.dt{color:var(--blue)}.dc{color:var(--dim)}
.frow{display:flex;align-items:center;gap:16px;margin:14px 0}
.fname{width:92px;font-size:14px}
.fblocks{flex:1;display:flex;gap:5px}
.fb{flex:1;height:26px;background:var(--accent);border-radius:3px}
.fnum{width:56px;text-align:right;font-family:Consolas,monospace;color:var(--dim);font-size:12.5px}
.layers{display:flex;gap:14px;flex:1}
.layer{flex:1;background:var(--panel);border:1px solid var(--line);border-radius:10px;
  padding:22px;display:flex;flex-direction:column;justify-content:center;gap:8px;transition:all .25s}
.layer:hover{border-color:var(--accent)}
.lnum{font-family:Consolas,monospace;font-size:38px;line-height:1;color:var(--dim)}
.l0 .lnum{color:#3a4a50}.l1 .lnum{color:#5b7a72}.l2 .lnum{color:#7aab94}.l3 .lnum{color:var(--accent)}
.lname{font-size:16px}.ldesc{font-size:12.5px;color:var(--dim)}
.banned{color:var(--dim);font-size:13px;font-family:Consolas,monospace}

/* 流程 */
.flowline{display:flex;align-items:center;justify-content:center;gap:0;flex:1;padding:0 20px}
.fstep{display:flex;flex-direction:column;align-items:center;gap:9px;flex:1;position:relative}
.fstep .circ{width:60px;height:60px;border-radius:50%;border:2px solid var(--line);
  background:var(--panel);display:flex;align-items:center;justify-content:center;
  font-family:Consolas,monospace;font-size:19px;color:var(--muted);transition:all .25s;z-index:2}
.fstep:hover .circ{border-color:var(--accent);color:var(--accent);transform:scale(1.08)}
.fstep .name{font-size:14px}
.fstep .sub{font-size:11.5px;color:var(--dim)}
.fstep:not(:last-child)::after{content:'';position:absolute;left:50%;top:30px;
  width:100%;height:2px;background:linear-gradient(90deg,var(--line),#1e3038);z-index:1}
.fstep.on .circ{background:var(--accent);border-color:var(--accent);color:#081014;font-weight:600}

/* 界面清单 */
.uigrid{display:grid;grid-template-columns:repeat(4,1fr);gap:12px;flex:1}
.uicard{background:var(--panel);border:1px solid var(--line);border-radius:9px;padding:14px;
  display:flex;flex-direction:column;gap:8px;transition:all .2s}
.uicard:hover{border-color:var(--accent)}
.uicard .tp{font-size:15px}
.uicard .st{font-size:11.5px;font-family:Consolas,monospace}
.s-ok{color:#8fd3a7}.s-half{color:#e0bd7c}.s-data{color:#e39a86}.s-no{color:#7c7c7c}

/* 状态矩阵 */
.stmatrix{display:grid;grid-template-columns:repeat(5,1fr);gap:10px;flex:1;align-content:start}
.stcell{background:var(--panel);border:1px solid var(--line);border-radius:8px;padding:11px;
  display:flex;flex-direction:column;gap:5px;font-size:13px}
.stcell .nm{font-size:13.5px}
.stcell .tag2{font-size:11px;font-family:Consolas,monospace}
.g-ok{border-left:3px solid #8fd3a7}
.g-half{border-left:3px solid #e0bd7c}
.g-data{border-left:3px solid #e39a86}
.g-no{border-left:3px solid #555}

/* 技能曲线 */
.ladder{display:flex;flex-direction:column;gap:0;flex:1;justify-content:center}
.rung{display:flex;align-items:center;gap:14px;padding:9px 0;border-bottom:1px solid #1b2b32}
.rung:last-child{border-bottom:none}
.rname{width:56px;font-size:14.5px}
.rbar{flex:1;height:22px;background:#0d181e;border-radius:3px;position:relative;overflow:hidden}
.rfill{height:100%;background:linear-gradient(90deg,#3d6b58,#9ed3b4);border-radius:3px;
  display:flex;align-items:center;justify-content:flex-end;padding-right:8px}
.rfill span{font-family:Consolas,monospace;font-size:11px;color:#08140e}
.rstat{width:66px;text-align:right;font-family:Consolas,monospace;font-size:12px;color:var(--dim)}
.rstat b{color:var(--accent);font-weight:400}

/* 权重 */
.wring{display:flex;align-items:center;justify-content:center;gap:50px;flex:1}
.wpie{width:220px;height:220px;border-radius:50%;position:relative;
  background:conic-gradient(#9ed3b4 0 42%,#e0bd7c 42% 62%,#7fb2c9 62% 80%,#b39ac9 80% 92%,#5f7271 92% 100%)}
.wpie::after{content:'';position:absolute;inset:52px;background:var(--bg);border-radius:50%}
.wlegend{display:flex;flex-direction:column;gap:10px;font-size:13.5px}
.wlg{display:flex;align-items:center;gap:9px}
.wsw{width:13px;height:13px;border-radius:3px}
.wval{margin-left:auto;font-family:Consolas,monospace;color:var(--accent);font-size:13px}

/* 资源 */
.resbars{display:flex;flex-direction:column;gap:12px;flex:1;justify-content:center}
.resrow{display:flex;align-items:center;gap:13px}
.resname{width:76px;font-size:13.5px}
.resbar{flex:1;height:14px;background:#0d181e;border-radius:3px;overflow:hidden}
.resfill{height:100%;border-radius:3px}
.resnum{width:52px;text-align:right;font-family:Consolas,monospace;font-size:12.5px;color:var(--dim)}
"""

# ═══════════════ 策划案 ═══════════════
plan_screens = []

plan_screens.append("""
<section class="screen">
 <div class="head"><span class="idx">01 / 07</span><h1>世界</h1><div class="rule"></div><span class="lbl">一栋楼 · 一个班次</span></div>
 <div class="body">
  <div class="row">
   <div class="chart" style="flex:1.2">
    <h3>楼</h3>
    <div style="display:flex;flex-direction:column;gap:12px;justify-content:center;flex:1">
     <div style="display:flex;gap:10px;align-items:center">
      <div style="width:52px;height:52px;border:1px solid #2a4048;border-radius:6px;background:#182832;display:flex;align-items:center;justify-content:center;font-family:Consolas;color:#9ed3b4">2F</div>
      <div style="flex:1;font-size:13.5px;color:#8fa5a3">私域 · 前厅 + 私室</div>
     </div>
     <div style="height:1px;background:#2a4048"></div>
     <div style="display:flex;gap:10px;align-items:center">
      <div style="width:52px;height:52px;border:1px solid #2a4048;border-radius:6px;background:#182832;display:flex;align-items:center;justify-content:center;font-family:Consolas;color:#9ed3b4">1F</div>
      <div style="flex:1;font-size:13.5px;color:#8fa5a3">公共 · 配给 / 制作 / 维护 / 档案</div>
     </div>
     <div style="height:1px;background:#2a4048"></div>
     <div style="display:flex;gap:10px;align-items:center">
      <div style="width:52px;height:52px;border:1px solid #2a4048;border-radius:6px;background:#0d181e;display:flex;align-items:center;justify-content:center;font-family:Consolas;color:#5f7271">OUT</div>
      <div style="flex:1;font-size:13.5px;color:#5f7271">外部 · 未实现</div>
     </div>
    </div>
   </div>
   <div class="chart" style="flex:1">
    <h3>两条路</h3>
    <div style="display:flex;flex-direction:column;gap:14px;justify-content:center;flex:1">
     <div style="font-size:13.5px;color:#8fa5a3">任意两个公共空间之间保证两条不共边路径。</div>
     <div style="display:flex;gap:8px;align-items:center">
      <div style="flex:1;height:5px;background:#9ed3b4;border-radius:3px"></div>
      <div style="font-family:Consolas;font-size:12px;color:#9ed3b4">PATH A</div>
     </div>
     <div style="display:flex;gap:8px;align-items:center">
      <div style="flex:1;height:5px;background:#e0bd7c;border-radius:3px"></div>
      <div style="font-family:Consolas;font-size:12px;color:#e0bd7c">PATH B</div>
     </div>
     <div style="font-size:12.5px;color:#5f7271">断一条不等于困死。</div>
    </div>
   </div>
  </div>
 </div>
</section>""")

plan_screens.append("""
<section class="screen">
 <div class="head"><span class="idx">02 / 07</span><h1>你是谁</h1><div class="rule"></div><span class="lbl">管理者 · 不下场</span></div>
 <div class="body">
  <div class="row">
   <div class="chart">
    <h3>能</h3>
    <div class="dgrid" style="grid-template-columns:repeat(3,1fr)">
     <div class="dcard"><div class="dname">安排采集</div></div>
     <div class="dcard"><div class="dname">定存储规则</div></div>
     <div class="dcard"><div class="dname">分配与配给</div></div>
     <div class="dcard"><div class="dname">封锁与征用</div></div>
     <div class="dcard"><div class="dname">登记 / 不登记</div></div>
     <div class="dcard"><div class="dname">强制指派</div></div>
    </div>
   </div>
   <div class="chart">
    <h3>不能</h3>
    <div class="dgrid" style="grid-template-columns:repeat(3,1fr)">
     <div class="dcard" style="opacity:.45"><div class="dname">替人干活</div></div>
     <div class="dcard" style="opacity:.45"><div class="dname">知道诊断</div></div>
     <div class="dcard" style="opacity:.45"><div class="dname">让所有人满意</div></div>
     <div class="dcard" style="opacity:.45"><div class="dname">保证不死人</div></div>
     <div class="dcard" style="opacity:.45"><div class="dname">看到客观真相</div></div>
     <div class="dcard" style="opacity:.45"><div class="dname">撤销死亡</div></div>
    </div>
   </div>
  </div>
 </div>
</section>""")

plan_screens.append("""
<section class="screen">
 <div class="head"><span class="idx">03 / 07</span><h1>核心循环</h1><div class="rule"></div><span class="lbl">六步</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>一段</h3>
   <div class="flowline">
    <div class="fstep on"><div class="circ">1</div><div class="name">看</div><div class="sub">名单 · 库存 · 报告</div></div>
    <div class="fstep"><div class="circ">2</div><div class="name">排</div><div class="sub">逐人或自动</div></div>
    <div class="fstep"><div class="circ">3</div><div class="name">征询</div><div class="sub">接受 / 讨价 / 拒绝</div></div>
    <div class="fstep"><div class="circ">4</div><div class="name">跑</div><div class="sub">走过去 · 等 · 干</div></div>
    <div class="fstep"><div class="circ">5</div><div class="name">结算</div><div class="sub">产出 · 变质 · 死亡</div></div>
    <div class="fstep"><div class="circ">6</div><div class="name">记</div><div class="sub">署名 · 边界</div></div>
   </div>
  </div>
  <div class="chart" style="height:110px">
   <h3>节奏</h3>
   <div class="legend"><div>一段 ≈ 6 小时</div><div>三段 = 一个班次</div><div>三个班次 = 一局</div></div>
  </div>
 </div>
</section>""")

plan_screens.append("""
<section class="screen">
 <div class="head"><span class="idx">04 / 07</span><h1>一段里</h1><div class="rule"></div><span class="lbl">七个环节</span></div>
 <div class="body">
  <div class="chart" style="flex:1;overflow:auto">
   <h3>环节与决定</h3>
   <table>
    <tr><th style="width:90px">环节</th><th>内容</th><th style="width:220px">你的决定</th></tr>
    <tr><td>排班</td><td>每人一个任务，容量有限</td><td>按技能 / 目标 / 人情</td></tr>
    <tr><td>征询</td><td>被安排的人给出结构化反应</td><td>接受讨价 / 换人 / 强制</td></tr>
    <tr><td>执行</td><td>走过去、等待、干活，有路途事件</td><td>要不要省时间承担风险</td></tr>
    <tr><td>配给</td><td>每人领一份，有人可能领不到</td><td>平均 / 绩效 / 按需</td></tr>
    <tr><td>登记</td><td>把库存写进账</td><td>如实 / 让账好看</td></tr>
    <tr><td>结算</td><td>吃、喝、病情、死亡</td><td>无决定，只有后果</td></tr>
    <tr><td>报告</td><td>三方各说一遍</td><td>无决定，只有阅读</td></tr>
   </table>
  </div>
 </div>
</section>""")

plan_screens.append("""
<section class="screen">
 <div class="head"><span class="idx">05 / 07</span><h1>终局</h1><div class="rule"></div><span class="lbl">三段署名</span></div>
 <div class="body">
  <div class="layers">
   <div class="layer"><div class="lnum" style="color:#e0bd7c">I</div><div class="lname">职称与身份</div><div class="ldesc">档案结论 · 只覆盖写进档案的部分</div></div>
   <div class="layer"><div class="lnum" style="color:#9ed3b4">II</div><div class="lname">互助与社区</div><div class="ldesc">在场者版本 · 只覆盖他看见的那几个人</div></div>
   <div class="layer"><div class="lnum" style="color:#7fb2c9">III</div><div class="lname">记录与责任</div><div class="ldesc">值班记录 · 只覆盖记录时点在场的动作</div></div>
  </div>
  <div class="chart" style="height:110px">
   <h3>死亡</h3>
   <div class="legend"><div>真的会死人</div><div>每例带决定性环节</div><div>每例带责任来源</div></div>
  </div>
 </div>
</section>""")

plan_screens.append("""
<section class="screen">
 <div class="head"><span class="idx">06 / 07</span><h1>节奏</h1><div class="rule"></div><span class="lbl">三段</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>班次推进</h3>
   <div style="display:flex;flex-direction:column;gap:0;justify-content:center;flex:1">
    <div class="rung"><div class="rname">第一班</div><div class="rbar"><div class="rfill" style="width:33%"><span>学规则</span></div></div><div class="rstat">3 段</div></div>
    <div class="rung"><div class="rname">第二班</div><div class="rbar"><div class="rfill" style="width:66%"><span>短缺 · 拒绝 · 第一次死</span></div></div><div class="rstat">3 段</div></div>
    <div class="rung"><div class="rname">第三班</div><div class="rbar"><div class="rfill" style="width:100%"><span>交班压力 · 取舍</span></div></div><div class="rstat">3 段</div></div>
   </div>
  </div>
 </div>
</section>""")

plan_screens.append("""
<section class="screen">
 <div class="head"><span class="idx">07 / 07</span><h1>不做什么</h1><div class="rule"></div><span class="lbl">四条</span></div>
 <div class="body">
  <div class="uigrid">
   <div class="uicard"><div class="tp">不做道德评分</div><div class="st s-no">没有好结局 / 坏结局</div></div>
   <div class="uicard"><div class="tp">不做全知视角</div><div class="st s-no">永远是有立场的信息</div></div>
   <div class="uicard"><div class="tp">不做诊断展示</div><div class="st s-no">只写可观察行为</div></div>
   <div class="uicard"><div class="tp">不做爽感循环</div><div class="st s-no">只有消耗与积累</div></div>
  </div>
 </div>
</section>""")

PLAN_ICONS = [
 '<svg viewBox="0 0 24 24"><path d="M3 21 V9 L12 3 L21 9 V21 Z"/><path d="M9 21 V14 H15 V21"/></svg>',
 '<svg viewBox="0 0 24 24"><circle cx="12" cy="8" r="4"/><path d="M4 21 C4 16 8 14 12 14 C16 14 20 16 20 21"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M21 12 A9 9 0 1 1 12 3"/><path d="M12 3 L12 12 L21 12"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M4 6 H20 M4 12 H20 M4 18 H20"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M12 3 L12 21 M5 21 H19"/><circle cx="12" cy="6" r="2"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M4 20 V4 M4 20 H20"/><path d="M8 16 L12 10 L16 13 L20 6"/></svg>',
 '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="9"/><path d="M8 8 L16 16 M16 8 L8 16"/></svg>',
]
PLAN_TITLES = ["世界","你是谁","核心循环","一段里","终局","节奏","不做什么"]

html = shell("策划案", len(plan_screens), "\n".join(plan_screens))
html = html.replace("<style>", "<style>" + EXTRA + "</style><script>window.__ICONS__=" + json.dumps(PLAN_ICONS, ensure_ascii=False) + ";window.__TITLES__=" + json.dumps(PLAN_TITLES, ensure_ascii=False) + ";</script><style>", 1)
html = html.replace("<script>", "<script>\n", 1)
(OUT / "plan.html").write_text(html, encoding="utf-8")
print("plan.html", len(html))
