import sys, json
sys.path.insert(0, r"D:\shift-pixel\tools")
from build_design_v2 import shell, OUT
from build_pages_v3 import EXTRA

S = []

S.append("""
<section class="screen">
 <div class="head"><span class="idx">01 / 06</span><h1>视觉基调</h1><div class="rule"></div><span class="lbl">冷硬工业体素</span></div>
 <div class="body">
  <div class="row">
   <div class="chart" style="flex:1.2"><h3>色板</h3>
    <div class="palette">
     <div class="sw" style="background:#0b141a"><span>#0b141a</span><em>底</em></div>
     <div class="sw" style="background:#15222b"><span>#15222b</span><em>面</em></div>
     <div class="sw" style="background:#2a4048"><span>#2a4048</span><em>线</em></div>
     <div class="sw" style="background:#5f7271"><span>#5f7271</span><em>暗</em></div>
     <div class="sw" style="background:#8fa5a3"><span>#8fa5a3</span><em>中</em></div>
     <div class="sw" style="background:#e1e3d6"><span>#e1e3d6</span><em>亮</em></div>
     <div class="sw" style="background:#9ed3b4"><span>#9ed3b4</span><em>好</em></div>
     <div class="sw" style="background:#e0bd7c"><span>#e0bd7c</span><em>警</em></div>
     <div class="sw" style="background:#e39a86"><span>#e39a86</span><em>坏</em></div>
    </div>
    <div style="margin-top:16px;color:#5f7271;font-size:12.5px">
      低饱和 · 冷灰绿 · 只有一个暖色（琥珀）用于警示
    </div>
   </div>
   <div class="chart"><h3>为什么</h3>
    <div class="legend" style="flex-direction:column;gap:14px;font-size:13.5px">
     <div>冷：这是机构，不是家</div>
     <div>灰绿：旧楼的水泥与旧漆</div>
     <div>低饱和：信息比情绪重要</div>
     <div>单一暖色：注意力有去处</div>
     <div style="color:#9ed3b4;margin-top:10px"><b>不用红色做危险色</b>——红色太直接</div>
    </div>
   </div>
  </div>
 </div>
</section>""")

S.append("""
<section class="screen">
 <div class="head"><span class="idx">02 / 06</span><h1>材质</h1><div class="rule"></div><span class="lbl">8 族 × 3 通道</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>程序化 PBR</h3>
   <table>
    <tr><th>材质族</th><th>用在哪</th><th>粗糙度</th><th>金属度</th><th>磨损表现</th></tr>
    <tr><td>水泥 concrete</td><td>墙、地、楼梯</td><td>0.92</td><td>0.0</td><td>起灰、边角崩</td></tr>
    <tr><td>抹灰 plaster</td><td>内墙</td><td>0.78</td><td>0.0</td><td>剥落、水渍</td></tr>
    <tr><td>漆面 painted_steel</td><td>门、柜、管道</td><td>0.60</td><td>0.25</td><td>掉漆露底</td></tr>
    <tr><td>钢 steel</td><td>框架、栏杆</td><td>0.42</td><td>0.65</td><td>锈斑</td></tr>
    <tr><td>布 cloth</td><td>床品、衣物</td><td>0.85</td><td>0.0</td><td>起球、褪色</td></tr>
    <tr><td>纸 paper</td><td>记录、标签</td><td>0.90</td><td>0.0</td><td>发黄、卷边</td></tr>
    <tr><td>橡胶 rubber</td><td>地面、脚垫</td><td>0.88</td><td>0.0</td><td>磨平、开裂</td></tr>
    <tr><td>亚麻 linoleum</td><td>走廊地面</td><td>0.86</td><td>0.0</td><td>走道中间磨白</td></tr>
   </table>
   <div style="margin-top:16px;color:#8fa5a3;font-size:13px">
    24 张 PNG（8 族 × albedo/normal/orm），全部程序生成，不采样外部图片。
   </div>
  </div>
 </div>
</section>""")

S.append("""
<section class="screen">
 <div class="head"><span class="idx">03 / 06</span><h1>光照</h1><div class="rule"></div><span class="lbl">只有两种光</span></div>
 <div class="body">
  <div class="row">
   <div class="chart"><h3>顶灯</h3>
    <div class="lampdemo">
     <div class="lamp"></div>
     <div class="lampcone"></div>
    </div>
    <div class="legend" style="margin-top:14px;flex-direction:column;gap:8px;font-size:13px">
     <div>冷白 6500K</div>
     <div>硬阴影，不柔和</div>
     <div>部分灯管坏掉 → 房间有暗角</div>
    </div>
   </div>
   <div class="chart"><h3>走廊尽头的窗</h3>
    <div class="windowdemo">
     <div class="winlight"></div>
    </div>
    <div class="legend" style="margin-top:14px;flex-direction:column;gap:8px;font-size:13px">
     <div>唯一自然光</div>
     <div>灰蓝色，不温暖</div>
     <div>逆光时看不清人脸</div>
    </div>
   </div>
  </div>
  <div class="chart" style="height:90px">
   <h3>不做</h3>
   <div class="legend" style="color:#e39a86"><div>不做体积光</div><div>不做泛光</div><div>不做色彩分级</div></div>
  </div>
 </div>
</section>""")

S.append("""
<section class="screen">
 <div class="head"><span class="idx">04 / 06</span><h1>音频</h1><div class="rule"></div><span class="lbl">四层</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>声音的层次</h3>
   <div class="audiolayers">
    <div class="al al1"><div class="al-n">环境底噪</div><div class="al-d">风机、水管、远处电梯</div><div class="al-v">一直在，很轻</div></div>
    <div class="al al2"><div class="al-n">空间声</div><div class="al-d">脚步、门开关、椅子拖动</div><div class="al-v">随位置变化</div></div>
    <div class="al al3"><div class="al-n">人声</div><div class="al-d">听不清内容，只有语调</div><div class="al-v">隔壁能听到</div></div>
    <div class="al al4"><div class="al-n">事件音</div><div class="al-d">短促、不 melodramatic</div><div class="al-v">只在关键节点</div></div>
   </div>
   <div style="margin-top:20px;color:#8fa5a3;font-size:13.5px">
    <b style="color:#9ed3b4">沉默是设计的一部分。</b>没有背景音乐。安静的时候就是安静的。
   </div>
  </div>
 </div>
</section>""")

S.append("""
<section class="screen">
 <div class="head"><span class="idx">05 / 06</span><h1>动画</h1><div class="rule"></div><span class="lbl">克制的</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>人物动作</h3>
   <table>
    <tr><th>动作</th><th>怎么做</th><th>时长</th></tr>
    <tr><td>走</td><td>体素整体位移 + 轻微上下颠</td><td>按距离</td></tr>
    <tr><td>停</td><td>身体前倾 2 度，然后静止</td><td>0.3s</td></tr>
    <tr><td>转身</td><td>Y 轴旋转，不做转身动画</td><td>0.2s</td></tr>
    <tr><td>坐</td><td>整体下移，腿折叠</td><td>0.4s</td></tr>
    <tr><td>递东西</td><td>手臂前伸，物品移到对方手边</td><td>0.5s</td></tr>
   </table>
   <div style="margin-top:18px">
    <h3 style="font-size:13px;color:#5f7271;letter-spacing:1.5px;margin-bottom:10px">镜头</h3>
    <div class="legend" style="flex-direction:column;gap:8px;font-size:13px">
     <div>跟随：第三人称，略高于肩</div>
     <div>转场：不做淡入淡出，直接切</div>
     <div>事件：镜头拉近 15%，不晃</div>
    </div>
   </div>
  </div>
 </div>
</section>""")

S.append("""
<section class="screen">
 <div class="head"><span class="idx">06 / 06</span><h1>UI 风格</h1><div class="rule"></div><span class="lbl">不像 UI</span></div>
 <div class="body">
  <div class="row">
   <div class="chart"><h3>是</h3>
    <div class="legend" style="flex-direction:column;gap:12px;font-size:13.5px;color:#9ed3b4">
     <div>细线框，1px</div>
     <div>等宽字体做数字</div>
     <div>大面积留白</div>
     <div>颜色只用来标记状态</div>
     <div>动效只有位移与透明度</div>
    </div>
   </div>
   <div class="chart"><h3>不是</h3>
    <div class="legend" style="flex-direction:column;gap:12px;font-size:13.5px;color:#e39a86">
     <div>不是卡片堆叠</div>
     <div>不是渐变按钮</div>
     <div>不是圆角大图标</div>
     <div>不是弹跳动画</div>
     <div>不是进度条满屏</div>
    </div>
   </div>
  </div>
  <div class="chart" style="height:110px">
   <h3>参考方向</h3>
   <div class="legend" style="color:#8fa5a3">
    <div>《Signalis》的冷</div>
    <div>《Papers, Please》的证件感</div>
    <div>《Stasis》的工业细节</div>
   </div>
  </div>
 </div>
</section>""")

CSS = """
.palette{display:grid;grid-template-columns:repeat(3,1fr);gap:10px}
.sw{height:74px;border-radius:6px;display:flex;flex-direction:column;justify-content:flex-end;padding:8px;border:1px solid #2a4048}
.sw span{font-family:Consolas;font-size:11px;color:#fff;text-shadow:0 1px 2px #000}
.sw em{font-style:normal;font-size:10.5px;color:#fff;opacity:.75}
.lampdemo{height:150px;position:relative;background:#0d181e;border-radius:6px;overflow:hidden}
.lamp{position:absolute;top:0;left:50%;transform:translateX(-50%);width:60px;height:8px;background:#c9d4cc}
.lampcone{position:absolute;top:8px;left:50%;transform:translateX(-50%);width:0;height:0;border-left:60px solid transparent;border-right:60px solid transparent;border-top:130px solid rgba(160,190,180,.12)}
.windowdemo{height:150px;position:relative;background:linear-gradient(135deg,#16242c,#1e3038);border-radius:6px;overflow:hidden}
.winlight{position:absolute;inset:20% 30%;background:linear-gradient(180deg,rgba(140,170,190,.25),transparent);transform:skewX(-12deg)}
.audiolayers{display:flex;flex-direction:column;gap:10px;flex:1;justify-content:center}
.al{padding:14px 18px;border-radius:8px;border:1px solid var(--line);display:flex;align-items:center;gap:18px;background:var(--panel2)}
.al1{border-left:4px solid #2a4048}.al2{border-left:4px solid #5f7271}.al3{border-left:4px solid #7fb2c9}.al4{border-left:4px solid #e0bd7c}
.al-n{width:90px;font-size:14px;color:var(--text)}
.al-d{flex:1;font-size:13px;color:#8fa5a3}
.al-v{width:110px;text-align:right;font-family:Consolas;font-size:11.5px;color:var(--dim)}
"""

ICONS = [
 '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="9"/><path d="M12 3 V21 M3 12 H21"/></svg>',
 '<svg viewBox="0 0 24 24"><rect x="3" y="3" width="7" height="7"/><rect x="14" y="3" width="7" height="7"/><rect x="3" y="14" width="7" height="7"/><rect x="14" y="14" width="7" height="7"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M12 3 V9"/><circle cx="12" cy="15" r="6"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M4 12 V18 H20 V12"/><path d="M8 12 V6 H16 V12"/></svg>',
 '<svg viewBox="0 0 24 24"><circle cx="12" cy="6" r="2"/><path d="M12 8 V15 M8 12 H16 M10 20 L12 15 L14 20"/></svg>',
 '<svg viewBox="0 0 24 24"><rect x="3" y="5" width="18" height="14" rx="2"/><path d="M3 10 H21"/></svg>',
]
TITLES = ["色板","材质","光照","音频","动画","UI"]

html = shell("音画设计", len(S), "\n".join(S))
html = html.replace("</style>", EXTRA + CSS + "</style>", 1)
html = html.replace("<script>", "<script>window.__ICONS__=" + json.dumps(ICONS, ensure_ascii=False) + ";window.__TITLES__=" + json.dumps(TITLES, ensure_ascii=False) + ";\n", 1)
html = html.replace("<style>", "<style>\n@font-face{font-family:'SHIFT-CJK';src:url('font.ttf') format('truetype');font-display:swap}\n", 1)
html = html.replace('"Microsoft YaHei UI","Microsoft YaHei",sans-serif', '"SHIFT-CJK","Microsoft YaHei UI","Microsoft YaHei",sans-serif')
(OUT/"audiovisual.html").write_text(html, encoding="utf-8")
print("audiovisual.html", len(html))
