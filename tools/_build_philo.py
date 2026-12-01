import sys, json
sys.path.insert(0, r"D:\shift-pixel\tools")
from build_design_v2 import shell, OUT
from build_pages_v3 import EXTRA

S = []
S.append("""
<section class="screen">
 <div class="head"><span class="idx">01 / 05</span><h1>为什么不给全知视角</h1><div class="rule"></div><span class="lbl">认识论</span></div>
 <div class="body">
  <div class="row">
   <div class="chart"><h3>不是美术选择</h3>
    <div class="legend" style="flex-direction:column;gap:16px;font-size:14px">
     <div>如果玩家能看到"客观真相"，</div>
     <div>那玩家就站在关系外面。</div>
     <div>但没有人站在关系外面。</div>
     <div style="color:#9ed3b4;margin-top:10px"><b>所以：</b>所有信息都有来源</div>
     <div style="color:#9ed3b4">所有来源都有立场</div>
     <div style="color:#9ed3b4">所有立场都覆盖不到全部</div>
    </div>
   </div>
   <div class="chart"><h3>具体做法</h3>
    <div class="legend" style="flex-direction:column;gap:12px;color:#8fa5a3;font-size:13.5px">
     <div>库存显示登记量，不是实际量</div>
     <div>报告有署名，同一件事多套说法</div>
     <div>精神状态只写行为频率，不写诊断</div>
     <div>终局三段各有署名与覆盖边界</div>
    </div>
   </div>
  </div>
 </div>
</section>""")

S.append("""
<section class="screen">
 <div class="head"><span class="idx">02 / 05</span><h1>客体关系</h1><div class="rule"></div><span class="lbl">理论根基</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>三个核心命题</h3>
   <div class="props">
    <div class="prop"><div class="pn">一</div><div class="pt">人不是被驱力推动，是被关系塑造</div><div class="pd">防御不是在防御"情绪"，是在保护某段关系不破裂。</div></div>
    <div class="prop"><div class="pn">二</div><div class="pt">同一种行为，在不同关系里意义不同</div><div class="pd">所以不能用一个标签定义一个人。</div></div>
    <div class="prop"><div class="pn">三</div><div class="pt">防御有代价，代价落在具体的人身上</div><div class="pd">所以每个防御都写"代价"，不是写"症状"。</div></div>
   </div>
  </div>
 </div>
</section>""")

S.append("""
<section class="screen">
 <div class="head"><span class="idx">03 / 05</span><h1>制度批判</h1><div class="rule"></div><span class="lbl">具体指向</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>不批判"体制"，批判可指认的机制</h3>
   <table>
    <tr><th style="width:180px">机制</th><th>具体是什么</th><th style="width:150px">卡住谁</th></tr>
    <tr><td>登记与实物的分离</td><td>账上有的东西，仓里不一定有</td><td>领不到的人</td></tr>
    <tr><td>配给的在岗优先</td><td>不在岗的人排在后面</td><td>病中/照料者</td></tr>
    <tr><td>隔离的期限复核</td><td>到期自动复核，但复核不等于放人</td><td>被隔离者</td></tr>
    <tr><td>代签制度</td><td>可以替别人签收</td><td>被代表的人</td></tr>
    <tr><td>绩效折算</td><td>不在册的时间不算产出</td><td>做隐形劳动的人</td></tr>
    <tr><td>档案的引用授权</td><td>写进去的话可以脱离语境被引用</td><td>被记录者</td></tr>
   </table>
  </div>
 </div>
</section>""")

S.append("""
<section class="screen">
 <div class="head"><span class="idx">04 / 05</span><h1>为什么不做道德评分</h1><div class="rule"></div><span class="lbl">立场</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>评分会做的事</h3>
   <div class="legend" style="flex-direction:column;gap:14px;font-size:14px">
    <div style="color:#e39a86">评分把复杂的关系压成一个数字</div>
    <div style="color:#e39a86">评分让玩家以为有一个"正确答案"</div>
    <div style="color:#e39a86">评分把责任从具体的人转移到"系统"</div>
   </div>
   <div style="margin-top:26px;color:#9ed3b4;font-size:14px">
    <b>所以终局不给总分。</b>给三段带署名的结论，每段说自己覆盖不到哪里。
   </div>
  </div>
 </div>
</section>""")

S.append("""
<section class="screen">
 <div class="head"><span class="idx">05 / 05</span><h1>这套设计想说什么</h1><div class="rule"></div><span class="lbl">一句话</span></div>
 <div class="body">
  <div class="chart" style="flex:1;justify-content:center">
   <div style="font-size:22px;line-height:2;color:#e1e3d6;text-align:center">
    你不可能完全理解另一个人，<br>
    但你可以选择不把他简化。<br>
    <span style="color:#8fa5a3;font-size:16px;display:block;margin-top:24px">
    这不是一个能赢的游戏。这是一个你能不能负责的游戏。
    </span>
   </div>
  </div>
 </div>
</section>""")

PHILO_CSS = """
.props{display:flex;flex-direction:column;gap:16px;flex:1;justify-content:center}
.prop{display:flex;align-items:flex-start;gap:18px;padding:18px 20px;background:var(--panel2);border:1px solid var(--line);border-radius:10px}
.pn{width:36px;height:36px;border-radius:50%;background:var(--accent);color:#081014;display:flex;align-items:center;justify-content:center;font-family:Consolas;font-size:16px;flex-shrink:0}
.pt{font-size:15px;color:var(--text);margin-bottom:6px}
.pd{font-size:13px;color:var(--dim);line-height:1.7}
"""

ICONS = [
 '<svg viewBox="0 0 24 24"><path d="M12 3 L20 7 V13 C20 17 16 20 12 21 C8 20 4 17 4 13 V7 Z"/></svg>',
 '<svg viewBox="0 0 24 24"><circle cx="8" cy="12" r="4"/><circle cx="16" cy="12" r="4"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M4 21 V9 L12 3 L21 9 V21 Z"/><path d="M9 21 V14 H15 V21"/></svg>',
 '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="9"/><path d="M8 8 L16 16 M16 8 L8 16"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M12 21 C12 21 4 15 4 9 A4 4 0 0 1 12 7 A4 4 0 0 1 20 9 C20 15 12 21 12 21Z"/></svg>',
]
TITLES = ["全知","客体关系","制度","不评分","一句话"]

html = shell("理论与立场", len(S), "\n".join(S))
html = html.replace("</style>", EXTRA + PHILO_CSS + "</style>", 1)
html = html.replace("<script>", "<script>window.__ICONS__=" + json.dumps(ICONS, ensure_ascii=False) + ";window.__TITLES__=" + json.dumps(TITLES, ensure_ascii=False) + ";\n", 1)
html = html.replace("<style>", "<style>\n@font-face{font-family:'SHIFT-CJK';src:url('font.ttf') format('truetype');font-display:swap}\n", 1)
html = html.replace('"Microsoft YaHei UI","Microsoft YaHei",sans-serif', '"SHIFT-CJK","Microsoft YaHei UI","Microsoft YaHei",sans-serif')
(OUT/"philosophy.html").write_text(html, encoding="utf-8")
print("philosophy.html", len(html))
