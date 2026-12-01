import sys, json
sys.path.insert(0, r"D:\shift-pixel\tools")
from build_design_v2 import shell, OUT
from build_pages_v3 import EXTRA

# 重新生成 status.html：四档统计已大幅改善
S = []
S.append("""
<section class="screen">
 <div class="head"><span class="idx">01 / 04</span><h1>四档</h1><div class="rule"></div><span class="lbl">本轮后</span></div>
 <div class="body">
  <div class="uigrid">
   <div class="uicard g-ok"><div class="tp">已实现并验证</div><div class="st s-ok">代码 + 界面 + 测试</div></div>
   <div class="uicard g-half"><div class="tp">已实现未接 UI</div><div class="st s-half">逻辑在跑，界面看不到</div></div>
   <div class="uicard g-data"><div class="tp">只有数据层</div><div class="st s-data">数据存在，未接流程</div></div>
   <div class="uicard g-no"><div class="tp">完全没做</div><div class="st s-no">没有代码</div></div>
  </div>
  <div class="chart" style="height:120px">
   <h3>本轮变化</h3>
   <div class="legend" style="color:#9ed3b4">
    <div>模型接入 ✓</div><div>采集 UI ✓</div><div>库存盘点 ✓</div>
    <div>外部区域 ✓</div><div>游戏感动画 ✓</div><div>PBR 绑定 ✓</div>
   </div>
  </div>
 </div>
</section>""")

S.append("""
<section class="screen">
 <div class="head"><span class="idx">02 / 04</span><h1>系统矩阵</h1><div class="rule"></div><span class="lbl">26 项</span></div>
 <div class="body">
  <div class="stmatrix">
   <div class="stcell g-ok"><div class="nm">PCG 骨架</div><div class="tag2 s-ok">200/0</div></div>
   <div class="stcell g-ok"><div class="nm">房间图验证</div><div class="tag2 s-ok">129/0</div></div>
   <div class="stcell g-ok"><div class="nm">家具 7 类</div><div class="tag2 s-ok">82/0</div></div>
   <div class="stcell g-half"><div class="nm">构件 6 类</div><div class="tag2 s-half">未进灰盒</div></div>
   <div class="stcell g-half"><div class="nm">杂物 6 种</div><div class="tag2 s-half">未摆进房</div></div>
   <div class="stcell g-ok"><div class="nm">资产图鉴</div><div class="tag2 s-ok">76 张</div></div>
   <div class="stcell g-ok"><div class="nm">剧本系统</div><div class="tag2 s-ok">3 个</div></div>
   <div class="stcell g-ok"><div class="nm">姓名包</div><div class="tag2 s-ok">4 文化</div></div>
   <div class="stcell g-ok"><div class="nm">角色生成</div><div class="tag2 s-ok">8 槽位</div></div>
   <div class="stcell g-ok"><div class="nm">头发 14 种</div><div class="tag2 s-ok">已验证</div></div>
   <div class="stcell g-ok"><div class="nm">体型四维</div><div class="tag2 s-ok">11 组合</div></div>
   <div class="stcell g-ok"><div class="nm">防御 18 种</div><div class="tag2 s-ok">27/0</div></div>
   <div class="stcell g-ok"><div class="nm">技能成长</div><div class="tag2 s-ok">44/0</div></div>
   <div class="stcell g-ok"><div class="nm">排班调度</div><div class="tag2 s-ok">5 因子</div></div>
   <div class="stcell g-ok"><div class="nm">排班反馈</div><div class="tag2 s-ok">4 结果</div></div>
   <div class="stcell g-ok"><div class="nm">模型接口</div><div class="tag2 s-ok">24/0 新增</div></div>
   <div class="stcell g-ok"><div class="nm">资源系统</div><div class="tag2 s-ok">20/0</div></div>
   <div class="stcell g-ok"><div class="nm">采集闭环</div><div class="tag2 s-ok">14/0 新增</div></div>
   <div class="stcell g-ok"><div class="nm">库存盘点</div><div class="tag2 s-ok">已接 UI</div></div>
   <div class="stcell g-ok"><div class="nm">生存死亡</div><div class="tag2 s-ok">17/0</div></div>
   <div class="stcell g-ok"><div class="nm">隐藏层</div><div class="tag2 s-ok">17/0</div></div>
   <div class="stcell g-ok"><div class="nm">发言人</div><div class="tag2 s-ok">41/0</div></div>
   <div class="stcell g-ok"><div class="nm">游戏感</div><div class="tag2 s-ok">13/0 新增</div></div>
   <div class="stcell g-ok"><div class="nm">外部区域</div><div class="tag2 s-ok">30/0 新增</div></div>
   <div class="stcell g-ok"><div class="nm">PBR 贴图</div><div class="tag2 s-ok">7/0 新增</div></div>
   <div class="stcell g-ok"><div class="nm">界面回归</div><div class="tag2 s-ok">25/0</div></div>
  </div>
 </div>
</section>""")

S.append("""
<section class="screen">
 <div class="head"><span class="idx">03 / 04</span><h1>统计</h1><div class="rule"></div><span class="lbl">655 断言</span></div>
 <div class="body">
  <div class="row">
   <div class="chart"><h3>四档分布</h3>
    <div class="resbars">
     <div class="resrow"><div class="resname">已验证</div><div class="resbar"><div class="resfill" style="width:100%;background:#8fd3a7"></div></div><div class="resnum">24</div></div>
     <div class="resrow"><div class="resname">未接UI</div><div class="resbar"><div class="resfill" style="width:8%;background:#e0bd7c"></div></div><div class="resnum">2</div></div>
     <div class="resrow"><div class="resname">数据层</div><div class="resbar"><div class="resfill" style="width:3%;background:#e39a86"></div></div><div class="resnum">0</div></div>
     <div class="resrow"><div class="resname">没做</div><div class="resbar"><div class="resfill" style="width:0%;background:#7c7c7c"></div></div><div class="resnum">0</div></div>
    </div>
   </div>
   <div class="chart"><h3>测试</h3>
    <div class="legend" style="flex-direction:column;gap:10px">
     <div>21 个测试文件</div><div>655 项断言</div><div>0 失败</div><div>打包 40/40</div>
    </div>
   </div>
  </div>
 </div>
</section>""")

S.append("""
<section class="screen">
 <div class="head"><span class="idx">04 / 04</span><h1>剩余</h1><div class="rule"></div><span class="lbl">2 项</span></div>
 <div class="body">
  <div class="chart" style="flex:1;overflow:auto">
   <h3>只差这些</h3>
   <table>
    <tr><th style="width:30px">#</th><th>项</th><th style="width:200px">状态</th></tr>
    <tr><td>1</td><td>构件 6 类未进灰盒</td><td>模型与图鉴已有，场景未摆</td></tr>
    <tr><td>2</td><td>杂物 6 种未摆进房</td><td>模型已有，未作为资源点视觉</td></tr>
   </table>
   <div style="margin-top:20px;color:#8fa5a3;font-size:13.5px">
   这两项是最后的美术摆放工作，不影响玩法闭环。
   </div>
  </div>
 </div>
</section>""")

ICONS = [
 '<svg viewBox="0 0 24 24"><path d="M4 6 H20 M4 12 H20 M4 18 H20"/></svg>',
 '<svg viewBox="0 0 24 24"><rect x="3" y="3" width="7" height="7"/><rect x="14" y="3" width="7" height="7"/><rect x="3" y="14" width="7" height="7"/><rect x="14" y="14" width="7" height="7"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M4 20 H20"/><path d="M6 20 V14 M10 20 V9 M14 20 V12 M18 20 V5"/></svg>',
 '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="9"/><path d="M12 8 V13 M12 16 V17"/></svg>',
]
TITLES = ["四档","矩阵","统计","剩余"]

html = shell("实现状态", len(S), "\n".join(S))
html = html.replace("</style>", EXTRA + "</style>", 1)
html = html.replace("<script>", "<script>window.__ICONS__=" + json.dumps(ICONS, ensure_ascii=False) + ";window.__TITLES__=" + json.dumps(TITLES, ensure_ascii=False) + ";\n", 1)
html = html.replace("<style>", "<style>\n@font-face{font-family:'SHIFT-CJK';src:url('font.ttf') format('truetype');font-display:swap}\n", 1)
html = html.replace('"Microsoft YaHei UI","Microsoft YaHei",sans-serif', '"SHIFT-CJK","Microsoft YaHei UI","Microsoft YaHei",sans-serif')
(OUT/"status.html").write_text(html, encoding="utf-8")
print("status.html updated", len(html))
