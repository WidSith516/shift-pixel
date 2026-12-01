import sys, json
sys.path.insert(0, r"D:\shift-pixel\tools")
from build_design_v2 import shell, OUT
from build_pages_v3 import EXTRA

# ══════ 流程 ══════
F = []
F.append("""
<section class="screen">
 <div class="head"><span class="idx">01 / 05</span><h1>全链</h1><div class="rule"></div><span class="lbl">八步</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>标题 → 终局</h3>
   <div class="flowline" style="flex-wrap:wrap;gap:18px">
    <div class="fstep on"><div class="circ">1</div><div class="name">标题</div><div class="sub">剧本列表</div></div>
    <div class="fstep"><div class="circ">2</div><div class="name">剧本</div><div class="sub">人数/物资</div></div>
    <div class="fstep"><div class="circ">3</div><div class="name">捏人</div><div class="sub">3D 预览</div></div>
    <div class="fstep"><div class="circ">4</div><div class="name">进楼</div><div class="sub">entrance</div></div>
    <div class="fstep"><div class="circ">5</div><div class="name">第一班</div><div class="sub">3 段</div></div>
    <div class="fstep"><div class="circ">6</div><div class="name">第二班</div><div class="sub">3 段</div></div>
    <div class="fstep"><div class="circ">7</div><div class="name">第三班</div><div class="sub">3 段</div></div>
    <div class="fstep"><div class="circ">8</div><div class="name">终局</div><div class="sub">三段署名</div></div>
   </div>
  </div>
 </div>
</section>""")

F.append("""
<section class="screen">
 <div class="head"><span class="idx">02 / 05</span><h1>入局</h1><div class="rule"></div><span class="lbl">四屏</span></div>
 <div class="body">
  <div class="uigrid">
   <div class="uicard"><div class="tp">标题页</div><div class="st s-ok">剧本自动扫描</div></div>
   <div class="uicard"><div class="tp">剧本详情</div><div class="st s-ok">人数/物资/目标</div></div>
   <div class="uicard"><div class="tp">捏人</div><div class="st s-ok">名单 + 3D 预览</div></div>
   <div class="uicard"><div class="tp">进楼</div><div class="st s-ok">entrance 节点</div></div>
  </div>
  <div class="chart" style="height:130px">
   <h3>已知断点</h3>
   <div class="legend" style="color:#e39a86"><div>点完「接这个班次」后直接进游戏，没有过渡</div><div>进楼后没有「第一段从这里开始」的提示</div></div>
  </div>
 </div>
</section>""")

F.append("""
<section class="screen">
 <div class="head"><span class="idx">03 / 05</span><h1>主界面</h1><div class="rule"></div><span class="lbl">四区</span></div>
 <div class="body">
  <div class="row">
   <div class="chart" style="flex:1.4"><h3>布局</h3>
    <div style="flex:1;display:flex;gap:8px">
     <div style="flex:1;background:#182832;border:1px solid #2a4048;border-radius:6px;display:flex;align-items:center;justify-content:center;font-size:12.5px;color:#8fa5a3">场景</div>
     <div style="width:150px;display:flex;flex-direction:column;gap:8px">
      <div style="flex:1;background:#182832;border:1px solid #2a4048;border-radius:6px;display:flex;align-items:center;justify-content:center;font-size:12.5px;color:#8fa5a3">人物</div>
      <div style="flex:1;background:#182832;border:1px solid #2a4048;border-radius:6px;display:flex;align-items:center;justify-content:center;font-size:12.5px;color:#8fa5a3">报告</div>
     </div>
    </div>
   </div>
   <div class="chart" style="flex:1"><h3>问题</h3>
    <div class="legend" style="flex-direction:column;gap:12px;color:#e39a86">
     <div>四区同屏，视线没有落点</div><div>报告默认占满右栏</div><div>资源数字埋在顶栏</div>
    </div>
   </div>
  </div>
 </div>
</section>""")

F.append("""
<section class="screen">
 <div class="head"><span class="idx">04 / 05</span><h1>界面清单</h1><div class="rule"></div><span class="lbl">12 项</span></div>
 <div class="body">
  <div class="uigrid">
   <div class="uicard"><div class="tp">标题页</div><div class="st s-ok">已实现</div></div>
   <div class="uicard"><div class="tp">捏人</div><div class="st s-ok">已实现</div></div>
   <div class="uicard"><div class="tp">主流程</div><div class="st s-ok">已实现</div></div>
   <div class="uicard"><div class="tp">排班预览</div><div class="st s-ok">已实现</div></div>
   <div class="uicard"><div class="tp">报告详情</div><div class="st s-ok">已实现</div></div>
   <div class="uicard"><div class="tp">终局</div><div class="st s-ok">已实现</div></div>
   <div class="uicard"><div class="tp">灰盒</div><div class="st s-ok">已实现</div></div>
   <div class="uicard"><div class="tp">资产图鉴</div><div class="st s-ok">已实现</div></div>
   <div class="uicard"><div class="tp">采集面板</div><div class="st s-no">没做</div></div>
   <div class="uicard"><div class="tp">库存盘点</div><div class="st s-no">没做</div></div>
   <div class="uicard"><div class="tp">外部区域</div><div class="st s-no">没做</div></div>
   <div class="uicard"><div class="tp">模型对话</div><div class="st s-no">没做</div></div>
  </div>
 </div>
</section>""")

F.append("""
<section class="screen">
 <div class="head"><span class="idx">05 / 05</span><h1>入口</h1><div class="rule"></div><span class="lbl">两平台</span></div>
 <div class="body">
  <div class="row">
   <div class="chart"><h3>Web</h3>
    <div style="display:flex;flex-direction:column;gap:10px;font-family:Consolas;font-size:13px;color:#8fa5a3">
     <div>index.html</div><div>?mode=graybox</div><div>assets.html</div><div>guide.html</div>
    </div>
   </div>
   <div class="chart"><h3>Windows</h3>
    <div style="display:flex;flex-direction:column;gap:10px;font-family:Consolas;font-size:13px;color:#8fa5a3">
     <div>SHIFT.exe</div><div>-- --room-graph-graybox</div><div>-- --skip-entry</div>
    </div>
   </div>
  </div>
 </div>
</section>""")

F_ICONS = [
 '<svg viewBox="0 0 24 24"><path d="M4 6 H20 M4 12 H14 M4 18 H10"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M3 21 V9 L12 3 L21 9 V21 Z"/></svg>',
 '<svg viewBox="0 0 24 24"><rect x="3" y="3" width="18" height="18" rx="2"/><path d="M3 9 H21 M15 9 V21"/></svg>',
 '<svg viewBox="0 0 24 24"><rect x="3" y="3" width="7" height="7"/><rect x="14" y="3" width="7" height="7"/><rect x="3" y="14" width="7" height="7"/><rect x="14" y="14" width="7" height="7"/></svg>',
 '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="9"/><path d="M8 12 H16 M12 8 V16"/></svg>',
]
F_TITLES = ["全链","入局","主界面","清单","入口"]

html = shell("流程与原型", len(F), "\n".join(F))
html = html.replace("</style>", EXTRA + "</style>", 1)
html = html.replace("<script>", "<script>window.__ICONS__=" + json.dumps(F_ICONS, ensure_ascii=False) + ";window.__TITLES__=" + json.dumps(F_TITLES, ensure_ascii=False) + ";\n", 1)
(OUT/"flow.html").write_text(html, encoding="utf-8")
print("flow.html", len(html))

# ══════ 状态 ══════
ST = []
ST.append("""
<section class="screen">
 <div class="head"><span class="idx">01 / 04</span><h1>四档</h1><div class="rule"></div><span class="lbl">定义</span></div>
 <div class="body">
  <div class="uigrid">
   <div class="uicard g-ok"><div class="tp">已实现并验证</div><div class="st s-ok">代码 + 界面 + 测试</div></div>
   <div class="uicard g-half"><div class="tp">已实现未接 UI</div><div class="st s-half">逻辑在跑，界面看不到</div></div>
   <div class="uicard g-data"><div class="tp">只有数据层</div><div class="st s-data">数据存在，未接流程</div></div>
   <div class="uicard g-no"><div class="tp">完全没做</div><div class="st s-no">没有代码</div></div>
  </div>
 </div>
</section>""")

ST.append("""
<section class="screen">
 <div class="head"><span class="idx">02 / 04</span><h1>系统矩阵</h1><div class="rule"></div><span class="lbl">26 项</span></div>
 <div class="body">
  <div class="stmatrix">
   <div class="stcell g-ok"><div class="nm">PCG 骨架</div><div class="tag2 s-ok">200/0</div></div>
   <div class="stcell g-ok"><div class="nm">房间图验证</div><div class="tag2 s-ok">129/0</div></div>
   <div class="stcell g-ok"><div class="nm">家具 7 类</div><div class="tag2 s-ok">78/0</div></div>
   <div class="stcell g-half"><div class="nm">构件 6 类</div><div class="tag2 s-half">未进灰盒</div></div>
   <div class="stcell g-half"><div class="nm">杂物 6 种</div><div class="tag2 s-half">未摆进房</div></div>
   <div class="stcell g-ok"><div class="nm">资产图鉴</div><div class="tag2 s-ok">76 张</div></div>
   <div class="stcell g-ok"><div class="nm">剧本系统</div><div class="tag2 s-ok">3 个</div></div>
   <div class="stcell g-ok"><div class="nm">姓名包</div><div class="tag2 s-ok">4 文化</div></div>
   <div class="stcell g-ok"><div class="nm">角色生成</div><div class="tag2 s-ok">8 槽位</div></div>
   <div class="stcell g-ok"><div class="nm">头发 14 种</div><div class="tag2 s-ok">新增</div></div>
   <div class="stcell g-ok"><div class="nm">体型四维</div><div class="tag2 s-ok">11 组合</div></div>
   <div class="stcell g-ok"><div class="nm">防御 18 种</div><div class="tag2 s-ok">27/0</div></div>
   <div class="stcell g-ok"><div class="nm">技能成长</div><div class="tag2 s-ok">44/0</div></div>
   <div class="stcell g-ok"><div class="nm">排班调度</div><div class="tag2 s-ok">5 因子</div></div>
   <div class="stcell g-ok"><div class="nm">排班反馈</div><div class="tag2 s-ok">4 结果</div></div>
   <div class="stcell g-data"><div class="nm">模型接口</div><div class="tag2 s-data">本地规则</div></div>
   <div class="stcell g-ok"><div class="nm">资源系统</div><div class="tag2 s-ok">20/0</div></div>
   <div class="stcell g-data"><div class="nm">采集闭环</div><div class="tag2 s-data">无界面</div></div>
   <div class="stcell g-ok"><div class="nm">生存死亡</div><div class="tag2 s-ok">17/0</div></div>
   <div class="stcell g-ok"><div class="nm">隐藏层</div><div class="tag2 s-ok">17/0</div></div>
   <div class="stcell g-ok"><div class="nm">发言人</div><div class="tag2 s-ok">41/0</div></div>
   <div class="stcell g-half"><div class="nm">游戏感</div><div class="tag2 s-half">动画未播</div></div>
   <div class="stcell g-ok"><div class="nm">体素磨损</div><div class="tag2 s-ok">20/0</div></div>
   <div class="stcell g-data"><div class="nm">PBR 贴图</div><div class="tag2 s-data">未绑定</div></div>
   <div class="stcell g-no"><div class="nm">外部区域</div><div class="tag2 s-no">没做</div></div>
   <div class="stcell g-no"><div class="nm">模型接入</div><div class="tag2 s-no">没做</div></div>
  </div>
 </div>
</section>""")

ST.append("""
<section class="screen">
 <div class="head"><span class="idx">03 / 04</span><h1>统计</h1><div class="rule"></div><span class="lbl">688 断言</span></div>
 <div class="body">
  <div class="row">
   <div class="chart"><h3>四档分布</h3>
    <div class="resbars">
     <div class="resrow"><div class="resname">已验证</div><div class="resbar"><div class="resfill" style="width:100%;background:#8fd3a7"></div></div><div class="resnum">15</div></div>
     <div class="resrow"><div class="resname">未接UI</div><div class="resbar"><div class="resfill" style="width:33%;background:#e0bd7c"></div></div><div class="resnum">5</div></div>
     <div class="resrow"><div class="resname">数据层</div><div class="resbar"><div class="resfill" style="width:27%;background:#e39a86"></div></div><div class="resnum">4</div></div>
     <div class="resrow"><div class="resname">没做</div><div class="resbar"><div class="resfill" style="width:13%;background:#7c7c7c"></div></div><div class="resnum">2</div></div>
    </div>
   </div>
   <div class="chart"><h3>测试</h3>
    <div class="legend" style="flex-direction:column;gap:10px">
     <div>13 个测试文件</div><div>688 项断言</div><div>0 失败</div><div>打包 40/40</div>
    </div>
   </div>
  </div>
 </div>
</section>""")

ST.append("""
<section class="screen">
 <div class="head"><span class="idx">04 / 04</span><h1>缺口</h1><div class="rule"></div><span class="lbl">按影响</span></div>
 <div class="body">
  <div class="chart" style="flex:1;overflow:auto">
   <h3>九条</h3>
   <table>
    <tr><th style="width:30px">#</th><th>缺口</th><th style="width:180px">影响</th></tr>
    <tr><td>1</td><td>模型未接</td><td>角色不是真反应</td></tr>
    <tr><td>2</td><td>采集 UI 没做</td><td>资源只减不增</td></tr>
    <tr><td>3</td><td>外部区域没做</td><td>没有「出去」</td></tr>
    <tr><td>4</td><td>库存盘点 UI</td><td>账实不符看不到</td></tr>
    <tr><td>5</td><td>构件/杂物未进灰盒</td><td>图鉴有场景无</td></tr>
    <tr><td>6</td><td>游戏感动画未播</td><td>反馈数据有画面没动</td></tr>
    <tr><td>7</td><td>PBR 未绑</td><td>材质纯色模拟</td></tr>
    <tr><td>8</td><td>技能/目标无管理页</td><td>只在角色面板</td></tr>
    <tr><td>9</td><td>声音层完全没有</td><td>无环境音</td></tr>
   </table>
  </div>
 </div>
</section>""")

ST_ICONS = [
 '<svg viewBox="0 0 24 24"><path d="M4 6 H20 M4 12 H20 M4 18 H20"/></svg>',
 '<svg viewBox="0 0 24 24"><rect x="3" y="3" width="7" height="7"/><rect x="14" y="3" width="7" height="7"/><rect x="3" y="14" width="7" height="7"/><rect x="14" y="14" width="7" height="7"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M4 20 H20"/><path d="M6 20 V14 M10 20 V9 M14 20 V12 M18 20 V5"/></svg>',
 '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="9"/><path d="M12 8 V13 M12 16 V17"/></svg>',
]
ST_TITLES = ["四档","矩阵","统计","缺口"]

html2 = shell("实现状态", len(ST), "\n".join(ST))
html2 = html2.replace("</style>", EXTRA + "</style>", 1)
html2 = html2.replace("<script>", "<script>window.__ICONS__=" + json.dumps(ST_ICONS, ensure_ascii=False) + ";window.__TITLES__=" + json.dumps(ST_TITLES, ensure_ascii=False) + ";\n", 1)
(OUT/"status.html").write_text(html2, encoding="utf-8")
print("status.html", len(html2))
