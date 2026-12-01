import sys, json
sys.path.insert(0, r"D:\shift-pixel\tools")
from build_design_v2 import shell, OUT
from build_pages_v3 import EXTRA

S = []

# 屏 1：24 种障碍矩阵
S.append("""
<section class="screen">
 <div class="head"><span class="idx">01 / 08</span><h1>24 种</h1><div class="rule"></div><span class="lbl">障碍</span></div>
 <div class="body">
  <div class="dgrid24">
   <div class="dc"><b>过度警觉</b><span>先看出口</span></div>
   <div class="dc"><b>解离</b><span>说到一半停住</span></div>
   <div class="dc"><b>情感麻木</b><span>好坏一个反应</span></div>
   <div class="dc"><b>侵入性回忆</b><span>闻到就停</span></div>
   <div class="dc"><b>强迫性检查</b><span>锁拉三次</span></div>
   <div class="dc"><b>社交回避</b><span>晚半小时吃饭</span></div>
   <div class="dc"><b>情绪失调</b><span>道歉和发火连着</span></div>
   <div class="dc"><b>躯体表达</b><span>手会抖</span></div>
   <div class="dc hot"><b>依恋焦虑</b><span>你什么时候回来</span></div>
   <div class="dc hot"><b>依恋回避</b><span>不用</span></div>
   <div class="dc hot"><b>完美主义</b><span>重做一遍</span></div>
   <div class="dc hot"><b>羞耻回避</b><span>被夸就低头</span></div>
   <div class="dc hot"><b>控制需求</b><span>东西要按他的摆</span></div>
   <div class="dc"><b>习得性无助</b><span>没用的</span></div>
   <div class="dc"><b>牺牲者情结</b><span>我没事你们先</span></div>
   <div class="dc"><b>慢性猜疑</b><span>为什么对我好</span></div>
   <div class="dc"><b>情感依赖</b><span>总跟着一个人</span></div>
   <div class="dc"><b>述情障碍</b><span>不知道</span></div>
   <div class="dc"><b>未处理的哀伤</b><span>用现在时说过去</span></div>
   <div class="dc"><b>耗竭</b><span>就是有点累</span></div>
   <div class="dc"><b>偏执</b><span>记下每句话</span></div>
   <div class="dc"><b>情绪压抑</b><span>手抖但声音稳</span></div>
   <div class="dc"><b>状态切换</b><span>语气突然变</span></div>
   <div class="dc"><b>慢性疼痛</b><span>习惯了</span></div>
  </div>
  <div style="margin-top:14px;color:#5f7271;font-size:12.5px">
   高张力 5 种（暖色标记）：依恋焦虑 / 依恋回避 / 完美主义 / 羞耻回避 / 控制需求
  </div>
 </div>
</section>""")

# 屏 2：26 种防御
S.append("""
<section class="screen">
 <div class="head"><span class="idx">02 / 08</span><h1>26 种</h1><div class="rule"></div><span class="lbl">防御</span></div>
 <div class="body">
  <div class="dgrid26">
   <div class="dc"><b>理智化</b><span>说成分析</span></div>
   <div class="dc"><b>投射</b><span>放到别人身上</span></div>
   <div class="dc"><b>反向形成</b><span>过度照顾</span></div>
   <div class="dc"><b>幽默</b><span>说成段子</span></div>
   <div class="dc"><b>升华</b><span>做到极细</span></div>
   <div class="dc"><b>否认</b><span>说没事</span></div>
   <div class="dc"><b>分裂</b><span>全好全坏</span></div>
   <div class="dc"><b>情感隔离</b><span>语气平</span></div>
   <div class="dc"><b>回避</b><span>绕着走</span></div>
   <div class="dc"><b>疏离</b><span>第三人称</span></div>
   <div class="dc"><b>检查</b><span>反复确认</span></div>
   <div class="dc"><b>躯体化</b><span>身上先难受</span></div>
   <div class="dc"><b>扫描</b><span>看出口</span></div>
   <div class="dc"><b>理想化</b><span>没有缺点</span></div>
   <div class="dc"><b>贬低</b><span>一文不值</span></div>
   <div class="dc"><b>全能控制</b><span>自己扛</span></div>
   <div class="dc"><b>被动攻击</b><span>答应但拖</span></div>
   <div class="dc"><b>向攻击者认同</b><span>我当年也这样</span></div>
   <div class="dc hot"><b>行动化</b><span>不说直接做</span></div>
   <div class="dc hot"><b>转向自身</b><span>我不配</span></div>
   <div class="dc hot"><b>解离性否认</b><span>不在了</span></div>
   <div class="dc hot"><b>原始理想化</b><span>只有他懂我</span></div>
   <div class="dc"><b>自我贬低</b><span>我做不好</span></div>
   <div class="dc hot"><b>投射性认同</b><span>直到你真的发火</span></div>
   <div class="dc"><b>三角化</b><span>找第三个人说</span></div>
   <div class="dc"><b>压抑</b><span>现在不想这个</span></div>
  </div>
  <div style="margin-top:14px;color:#5f7271;font-size:12.5px">
   高张力 5 种（暖色标记）：行动化 / 转向自身 / 解离性否认 / 原始理想化 / 投射性认同
  </div>
 </div>
</section>""")

# 屏 3：概率映射
S.append("""
<section class="screen">
 <div class="head"><span class="idx">03 / 08</span><h1>概率映射</h1><div class="rule"></div><span class="lbl">不硬绑定</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>障碍 → 防御：加权，不是固定</h3>
   <table>
    <tr><th style="width:130px">障碍</th><th>常见防御（权重）</th><th style="width:150px">不典型但可能</th></tr>
    <tr><td>过度警觉</td><td>扫描 0.42 / 检查 0.28 / 回避 0.18 / 理智化 0.12</td><td>幽默</td></tr>
    <tr><td>依恋焦虑</td><td>反向形成 0.28 / 理想化 0.26 / 投射 0.24 / 行动化 0.22</td><td>疏离</td></tr>
    <tr><td>依恋回避</td><td>疏离 0.38 / 全能控制 0.26 / 理智化 0.20 / 回避 0.16</td><td>反向形成</td></tr>
    <tr><td>完美主义</td><td>升华 0.34 / 检查 0.26 / 理智化 0.22 / 全能控制 0.18</td><td>被动攻击</td></tr>
    <tr><td>羞耻回避</td><td>回避 0.32 / 自我贬低 0.26 / 反向形成 0.22 / 幽默 0.20</td><td>行动化</td></tr>
   </table>
   <div style="margin-top:20px;color:#8fa5a3;font-size:13.5px">
    每种障碍有 4 个加权防御，但实际抽到哪个由情境与历史决定。<br>
    「不典型但可能」的组合会出现，只是概率低——这让人物不被标签锁死。
   </div>
  </div>
 </div>
</section>""")

# 屏 4：共病
S.append("""
<section class="screen">
 <div class="head"><span class="idx">04 / 08</span><h1>共病</h1><div class="rule"></div><span class="lbl">最多三种</span></div>
 <div class="body">
  <div class="row">
   <div class="chart"><h3>主次权重</h3>
    <div class="comorb">
     <div class="cb main"><b>主要</b><span>创伤反应</span><em>权重 1.0</em></div>
     <div class="cb sec"><b>次要</b><span>依恋回避</span><em>权重 0.6</em></div>
     <div class="cb ter"><b>第三</b><span>慢性疼痛</span><em>权重 0.3</em></div>
    </div>
   </div>
   <div class="chart"><h3>为什么</h3>
    <div class="legend" style="flex-direction:column;gap:14px;font-size:13.5px">
     <div>真实的人不会只有一个标签</div>
     <div>主次权重决定哪个先被触发</div>
     <div>第三层只贡献底色，不主导行为</div>
     <div style="color:#9ed3b4;margin-top:10px"><b>组合本身就是叙事</b></div>
    </div>
   </div>
  </div>
 </div>
</section>""")

# 屏 5：防御失效
S.append("""
<section class="screen">
 <div class="head"><span class="idx">05 / 08</span><h1>防御失效</h1><div class="rule"></div><span class="lbl">三阶段</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>前兆 → 临界 → 崩溃</h3>
   <table>
    <tr><th>防御</th><th>前兆（可观察）</th><th>临界</th><th>崩溃后</th></tr>
    <tr><td>理智化</td><td>分析越来越快，句子越来越短</td><td>开始重复同一句话</td><td>突然沉默或崩溃</td></tr>
    <tr><td>否认</td><td>身体症状加重但更坚持没事</td><td>手抖到拿不住东西</td><td>承认时已经太晚</td></tr>
    <tr><td>分裂</td><td>对同一个人的评价剧烈摇摆</td><td>开始对所有人都不信任</td><td>彻底切断关系</td></tr>
    <tr><td>情感隔离</td><td>讲述时越来越平</td><td>讲到自己的事像讲别人</td><td>某个触发点突然崩溃</td></tr>
    <tr><td>回避</td><td>绕的路线越来越长</td><td>开始不吃饭</td><td>无法出门</td></tr>
    <tr><td>全能控制</td><td>越来越累，越来越不肯放手</td><td>手开始抖但继续干</td><td>倒下</td></tr>
    <tr><td>被动攻击</td><td>拖延越来越久</td><td>开始公开抱怨</td><td>正面爆发</td></tr>
    <tr><td>投射性认同</td><td>不断试探</td><td>对方开始真的按他预期反应</td><td>关系彻底变成他怕的样子</td></tr>
   </table>
   <div style="margin-top:18px;color:#e0bd7c;font-size:13.5px">
    前兆是可观察的——玩家有机会干预。临界之后干预难度大增。崩溃后不可逆。
   </div>
  </div>
 </div>
</section>""")

# 屏 6：社交内容与记忆
S.append("""
<section class="screen">
 <div class="head"><span class="idx">06 / 08</span><h1>社交 → 记忆</h1><div class="rule"></div><span class="lbl">四层</span></div>
 <div class="body">
  <div class="layers4">
   <div class="l4 l4a"><div class="l4n">行为</div><div class="l4d">谁在什么房间做了什么</div><div class="l4e">20 种可观察行为</div></div>
   <div class="l4 l4b"><div class="l4n">目击</div><div class="l4d">同房 100%，隔壁 40%</div><div class="l4e">有人看见才算发生</div></div>
   <div class="l4 l4c"><div class="l4n">记忆</div><div class="l4d">随时间长，准确度下降</div><div class="l4e">只留最近 20 条</div></div>
   <div class="l4 l4d"><div class="l4n">说法</div><div class="l4d">准确度决定措辞</div><div class="l4e">≥0.85 原样 / ≥0.6 加「好像」/ ≥0.4 模糊 / 其他 夸张</div></div>
  </div>
  <div class="chart" style="height:100px">
   <h3>再往上</h3>
   <div class="legend"><div>多个说法合并 → 谣传（更不准、更夸张）</div><div>谣传被 3 人以上重复 → 舆情</div></div>
  </div>
 </div>
</section>""")

# 屏 7：心智模型
S.append("""
<section class="screen">
 <div class="head"><span class="idx">07 / 08</span><h1>心智模型</h1><div class="rule"></div><span class="lbl">他以为的</span></div>
 <div class="body">
  <div class="row">
   <div class="chart"><h3>不是真实关系，是他以为</h3>
    <div class="legend" style="flex-direction:column;gap:12px;font-size:13.5px">
     <div>看见行为 → 印象累积</div>
     <div>印象 → 他的行为倾向</div>
     <div>他以为 ≠ 实际关系</div>
     <div style="color:#9ed3b4;margin-top:8px">两个人可能互相误会</div>
    </div>
   </div>
   <div class="chart"><h3>印象 → 行为</h3>
    <table>
     <tr><th>印象</th><th>表现</th></tr>
     <tr><td>≤ −0.5</td><td>避开</td></tr>
     <tr><td>≤ −0.2</td><td>冷淡</td></tr>
     <tr><td>−0.2 ~ 0.2</td><td>中性</td></tr>
     <tr><td>≥ 0.2</td><td>温和</td></tr>
     <tr><td>≥ 0.5</td><td>主动靠近</td></tr>
    </table>
   </div>
  </div>
 </div>
</section>""")

# 屏 8：观察与叙事
S.append("""
<section class="screen">
 <div class="head"><span class="idx">08 / 08</span><h1>你只能观察</h1><div class="rule"></div><span class="lbl">无数值</span></div>
 <div class="body">
  <div class="row">
   <div class="chart"><h3>你会看到</h3>
    <div class="legend" style="flex-direction:column;gap:10px;font-size:13.5px;color:#9ed3b4">
     <div>同房间的行为</div>
     <div>隔壁的声音</div>
     <div>别人转述的说法</div>
     <div>谣传与舆情</div>
     <div>色相与分形的变化</div>
    </div>
   </div>
   <div class="chart"><h3>你不会看到</h3>
    <div class="legend" style="flex-direction:column;gap:10px;font-size:13.5px;color:#e39a86">
     <div>张力数值</div>
     <div>关系分数</div>
     <div>诊断名称</div>
     <div>别人的内心</div>
     <div>事件的真实原因</div>
    </div>
   </div>
  </div>
  <div class="chart" style="height:110px">
   <h3>叙事原则</h3>
   <div class="legend" style="color:#8fa5a3">
    <div>只外显，不阐释</div>
    <div>写「他停住了」，不写「他因为创伤而解离」</div>
    <div>写「听说他出事了」，不写「他的焦虑指数是 78」</div>
   </div>
  </div>
 </div>
</section>""")

CSS = """
.dgrid24{display:grid;grid-template-columns:repeat(6,1fr);gap:9px;flex:1;align-content:center}
.dgrid26{display:grid;grid-template-columns:repeat(7,1fr);gap:8px;flex:1;align-content:center}
.dc{background:var(--panel);border:1px solid var(--line);border-radius:7px;padding:10px 11px;display:flex;flex-direction:column;gap:4px}
.dc b{font-size:12.5px;color:var(--text);font-weight:500}
.dc span{font-size:10.5px;color:var(--dim);line-height:1.5}
.dc.hot{border-color:#5c502f;background:#231d12}
.dc.hot b{color:var(--amber)}
.comorb{display:flex;flex-direction:column;gap:10px;flex:1;justify-content:center}
.cb{display:flex;align-items:center;gap:14px;padding:16px 18px;border-radius:9px;border:1px solid var(--line)}
.cb b{width:48px;font-size:11px;font-family:Consolas;letter-spacing:1px}
.cb span{flex:1;font-size:15px}
.cb em{font-style:normal;font-family:Consolas;font-size:12px;color:var(--dim)}
.cb.main{background:#1a3028;border-color:#3d6b58}
.cb.main b{color:#9ed3b4}
.cb.sec{background:#231d12;border-color:#5c502f;margin-left:24px}
.cb.sec b{color:var(--amber)}
.cb.ter{background:#1c1c1c;border-color:#333;margin-left:48px;opacity:.8}
.cb.ter b{color:#7c7c7c}
.layers4{display:flex;gap:12px;flex:1}
.l4{flex:1;border-radius:9px;padding:18px;display:flex;flex-direction:column;gap:8px;justify-content:center;border:1px solid var(--line)}
.l4a{background:#16242c;border-left:3px solid #7fb2c9}
.l4b{background:#1a2620;border-left:3px solid #9ed3b4}
.l4c{background:#231d12;border-left:3px solid var(--amber)}
.l4d{background:#241a1a;border-left:3px solid #e39a86}
.l4n{font-size:15px;color:var(--text)}
.l4d{font-size:12.5px;color:#8fa5a3;line-height:1.7}
.l4e{font-size:11px;color:var(--dim);margin-top:6px}
"""

ICONS = [
 '<svg viewBox="0 0 24 24"><rect x="3" y="3" width="7" height="7"/><rect x="14" y="3" width="7" height="7"/><rect x="3" y="14" width="7" height="7"/><rect x="14" y="14" width="7" height="7"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M12 3 L20 7 V13 C20 17 16 20 12 21 C8 20 4 17 4 13 V7 Z"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M4 12 H9 M15 12 H20"/><circle cx="12" cy="12" r="3"/></svg>',
 '<svg viewBox="0 0 24 24"><circle cx="8" cy="12" r="3"/><circle cx="16" cy="12" r="3"/><path d="M11 12 H13"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M12 3 V21 M5 8 L12 15 L19 8"/></svg>',
 '<svg viewBox="0 0 24 24"><circle cx="12" cy="8" r="3"/><circle cx="6" cy="18" r="3"/><circle cx="18" cy="18" r="3"/><path d="M12 11 L6 15 M12 11 L18 15"/></svg>',
 '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="9"/><path d="M12 7 V13 L16 15"/></svg>',
 '<svg viewBox="0 0 24 24"><circle cx="12" cy="8" r="4"/><path d="M4 21 C4 16 8 14 12 14"/></svg>',
]
TITLES = ["24障碍","26防御","概率","共病","失效","社交","心智","观察"]

html = shell("精神障碍与防御", len(S), "\n".join(S))
html = html.replace("</style>", EXTRA + CSS + "</style>", 1)
html = html.replace("<script>", "<script>window.__ICONS__=" + json.dumps(ICONS, ensure_ascii=False) + ";window.__TITLES__=" + json.dumps(TITLES, ensure_ascii=False) + ";\n", 1)
html = html.replace("<style>", "<style>\n@font-face{font-family:'SHIFT-CJK';src:url('font.ttf') format('truetype');font-display:swap}\n", 1)
html = html.replace('"Microsoft YaHei UI","Microsoft YaHei",sans-serif', '"SHIFT-CJK","Microsoft YaHei UI","Microsoft YaHei",sans-serif')
(OUT/"psyche.html").write_text(html, encoding="utf-8")
print("psyche.html", len(html))
