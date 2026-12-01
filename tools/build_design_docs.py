import json
from pathlib import Path

ROOT = Path(r"D:\shift-pixel")
OUT = ROOT / "deliverables" / "design"
OUT.mkdir(parents=True, exist_ok=True)

COMMON_CSS = """
:root{--bg:#0b141a;--panel:#15222b;--panel2:#1c2b32;--line:#3b565d;--text:#e1e3d6;--muted:#9bafad;
--dim:#7f9390;--accent:#a4c6a8;--amber:#d9b983;--bad:#e1a28f;--blue:#7ba7b8}
*{box-sizing:border-box}
body{margin:0;background:var(--bg);color:var(--text);font:16px/1.85 "Microsoft YaHei UI","Microsoft YaHei",sans-serif}
nav.top{position:sticky;top:0;z-index:50;background:rgba(11,20,26,.96);border-bottom:1px solid var(--line);
padding:10px 26px;display:flex;gap:18px;align-items:center;flex-wrap:wrap;font-size:14px}
nav.top b{color:var(--accent);font-size:15px}
nav.top a{color:var(--blue);text-decoration:none;padding:3px 8px;border-radius:4px}
nav.top a:hover{background:var(--panel2)}
nav.top a.cur{background:var(--panel2);color:var(--accent);border:1px solid var(--line)}
main{padding:26px 34px 90px;max-width:1180px;margin:0 auto}
h1{font-size:27px;margin:0 0 6px;font-weight:600}
.lede{color:var(--muted);font-size:15px;margin-bottom:26px}
h2{font-size:20px;color:var(--accent);margin:38px 0 14px;border-bottom:1px solid var(--line);padding-bottom:8px}
h3{font-size:16px;color:var(--amber);margin:24px 0 10px}
h4{font-size:15px;margin:18px 0 8px;color:var(--text)}
.card{background:var(--panel);border:1px solid var(--line);border-radius:8px;padding:16px 20px;margin:14px 0}
code{background:#0e181d;padding:2px 6px;border-radius:3px;font-family:Consolas,monospace;font-size:13.5px;color:var(--accent)}
pre{background:#0e181d;border:1px solid #24343a;border-radius:6px;padding:13px 16px;overflow:auto;
font-family:Consolas,monospace;font-size:13.5px;line-height:1.65}
pre code{background:none;padding:0}
table{border-collapse:collapse;width:100%;margin:12px 0;font-size:14.5px}
th,td{border:1px solid #24343a;padding:9px 12px;text-align:left;vertical-align:top}
th{background:var(--panel2);color:var(--muted);font-weight:500}
ul,ol{margin:9px 0;padding-left:25px}
li{margin:5px 0}
.tag{display:inline-block;padding:1px 8px;border-radius:3px;font-size:12.5px;font-family:Consolas,monospace;white-space:nowrap}
.t-done{background:#1e3a2c;color:#9fd0b8;border:1px solid #2f5c45}
.t-ui{background:#3a3320;color:#e5c07f;border:1px solid #5c502f}
.t-data{background:#3a2a24;color:#e2a19b;border:1px solid #5c4038}
.t-none{background:#2b2b2b;color:#8f8f8f;border:1px solid #444}
.ok{border-left:3px solid var(--accent);padding-left:15px;margin:13px 0;color:var(--accent)}
.warn{border-left:3px solid var(--bad);padding-left:15px;margin:13px 0;color:var(--bad)}
.note{border-left:3px solid var(--amber);padding-left:15px;margin:13px 0;color:var(--amber)}
.grid2{display:grid;grid-template-columns:1fr 1fr;gap:14px}
.grid3{display:grid;grid-template-columns:repeat(3,1fr);gap:12px}
.kpi{background:var(--panel);border:1px solid var(--line);border-radius:8px;padding:14px 16px}
.kpi b{display:block;font-size:23px;color:var(--accent);font-family:Consolas,monospace}
.kpi span{color:var(--muted);font-size:13px}
.flow{display:flex;gap:8px;flex-wrap:wrap;margin:16px 0}
.step{flex:1;min-width:120px;background:var(--panel2);border:1px solid var(--line);border-radius:6px;padding:11px 13px;font-size:14px}
.step b{display:block;color:var(--amber);margin-bottom:3px;font-size:13px}
.big{font-size:17px}
a{color:var(--blue)}
@media(max-width:900px){.grid2,.grid3{grid-template-columns:1fr}}
"""

PAGES = [
    ("index.html", "总览"),
    ("plan.html", "策划案"),
    ("systems.html", "系统与数值"),
    ("flow.html", "流程与原型"),
    ("status.html", "实现状态"),
]


def nav(current: str) -> str:
    links = []
    for f, label in PAGES:
        cls = ' class="cur"' if f == current else ""
        links.append(f'<a href="{f}"{cls}>{label}</a>')
    return ('<nav class="top"><b>SHIFT</b>' + "".join(links) + "</nav>")


def page(name: str, title: str, body: str) -> str:
    return f"""<!DOCTYPE html>
<html lang="zh"><head><meta charset="utf-8"><title>SHIFT · {title}</title>
<style>{COMMON_CSS}</style></head><body>
{nav(name)}
<main>
{body}
</main></body></html>"""


def write(name: str, title: str, body: str):
    (OUT / name).write_text(page(name, title, body), encoding="utf-8")
    print("wrote", name, len(body))


INDEX = """
<h1>SHIFT · 交班之后</h1>
<div class="lede">完整策划案与设计验收文档 · 2026-11-09</div>

<div class="card">
<p class="big"><b>这是什么</b></p>
<p>一份可以逐页看的完整设计文档：策划案、系统与数值、流程与页面原型、以及当前实现的真实状态。</p>
<p>文档分四页，顶部可跳转。每页都标注了哪些是已实现并验证过的、哪些只有数据层、哪些完全没做。</p>
</div>

<h2>四个数字</h2>
<div class="grid3">
<div class="kpi"><b>19</b><span>体素资产类型（家具 7 / 构件 6 / 杂物 6）</span></div>
<div class="kpi"><b>76</b><span>实机渲染的资产图（19 × 4 角度）</span></div>
<div class="kpi"><b>688</b><span>自动化断言（13 个测试文件，0 失败）</span></div>
<div class="kpi"><b>46</b><span>GDScript 系统文件，11,475 行</span></div>
</div>

<h2>文档结构</h2>
<table>
<tr><th style="width:140px">页面</th><th>内容</th></tr>
<tr><td><a href="plan.html"><b>策划案</b></a></td><td>世界设定、玩家角色、核心循环、每段做什么、终局。写的是<b>完整形态</b>，不区分已实现与否。</td></tr>
<tr><td><a href="systems.html"><b>系统与数值</b></a></td><td>技能成长表、排班权重、资源与变质、生存压力、心理与隐藏层、发言人系统。带具体数字。</td></tr>
<tr><td><a href="flow.html"><b>流程与原型</b></a></td><td>从标题到终局的完整流程图，每个界面的截图与标注。</td></tr>
<tr><td><a href="status.html"><b>实现状态</b></a></td><td>每个系统四档状态 + 证据 + 缺口清单。这是验收用的那一页。</td></tr>
</table>

<h2>当前可玩的部分</h2>
<div class="card">
<p><b>Web 构建</b>：<a href="../SHIFT_Web_v0.4/index.html">index.html</a>（入局链 + 灰盒）</p>
<p><b>资产图鉴</b>：<a href="../SHIFT_体素资产图鉴.html">SHIFT_体素资产图鉴.html</a>（76 张实机图）</p>
<p><b>操作指引</b>：<a href="../SHIFT_操作指引_v0.4.html">SHIFT_操作指引_v0.4.html</a></p>
<p><b>Windows 包</b>：<code>deliverables/SHIFT_Windows_v0.4/SHIFT.exe</code></p>
</div>

<h2>这份文档不做什么</h2>
<div class="warn">
<p>不构成建筑规范、ADA、临床诊断或最终美术签核。</p>
<p>文档里的数值是当前实现的真实参数，不是理想值；标为"没做"的部分是真的没做，不是"待优化"。</p>
</div>
"""

write("index.html", "总览", INDEX)
print("done index")


PLAN = """
<h1>策划案：SHIFT · 交班之后</h1>
<div class="lede">写的是完整形态。实现到哪一步，见<a href="status.html">实现状态</a>。</div>

<h2>一、世界</h2>
<div class="card">
<p><b>你被派到一栋楼里接一个班。</b></p>
<p>楼里已经有人住着。他们不是你的下属，也不是你的病人。他们是这段班次的居民——有活要干，有账要记，有人要照顾，有人不想被看见。</p>
<p>你带了一个班次的时间。班次结束，你要交出去：账、人、记录。交不出去也算交，但会有人来问。</p>
</div>

<h3>楼是什么</h3>
<p>一栋双层建筑，程序生成。一层是公共区（配给、制作、维护、档案、会客），二层是私域（前厅 + 私室）。</p>
<p>楼层之间有两部楼梯。任意两个公共空间之间保证有两条不共边的路径——这不是为了好看，是因为断一条路不应该等于困死。</p>

<h3>外面是什么</h3>
<p class="warn">外部区域尚未实现。策划中的形态：居民可以申请外出，进入独立的 PCG 外部场景采集或交涉，回来时带东西与消息，也可能带伤。</p>
<p>外部不是一个大地图，是若干个可进出的独立场景。出去一次是一段时间，不是一次点击。</p>

<h2>二、你是谁</h2>
<div class="card">
<p><b>你是管理者。你不下场。</b></p>
<p>你不能替居民干活，不能替他们感受，也不能替他们说话。你能做的只有：</p>
<ul>
<li>安排采集任务</li>
<li>定存储规则</li>
<li>分配与配给</li>
<li>封锁与征用</li>
</ul>
<p>这些决定都有代价，而且代价落在具体的人身上。</p>
</div>

<h3>你不全知</h3>
<p>你看到的库存是<b>登记量</b>，不是实际量。两者可能不一致——有人藏了东西，有人没登记就取用了，有人代签了别人的名字。</p>
<p>你看到的人是<b>出勤与完成</b>，不是他们的内心。异常行为要累积到一定次数，你才会看到一句描述；诊断词你永远不会看到。</p>

<h2>三、核心循环</h2>
<div class="flow">
<div class="step"><b>1. 看</b>看名单、看库存、看上一段的报告</div>
<div class="step"><b>2. 排</b>给每个人安排任务，或让后台按权重自动排</div>
<div class="step"><b>3. 征询</b>每个人对安排有反应：接受、讨价、拒绝</div>
<div class="step"><b>4. 跑</b>一段时间推进，人真的走过去、干活、等待</div>
<div class="step"><b>5. 结算</b>产出、消耗、变质、短缺、病情、可能的死亡</div>
<div class="step"><b>6. 记</b>报告生成，每条带署名与覆盖边界</div>
</div>

<p>一段约 6 小时游戏时间。三个段是一个班次。三个班次是整局。</p>

<h2>四、一段里发生什么</h2>
<table>
<tr><th style="width:110px">环节</th><th>内容</th><th>玩家的决定</th></tr>
<tr><td>排班</td><td>每人一个任务，容量有限（如配给台 2 人）</td><td>按技能排、按目标排、还是按人情排</td></tr>
<tr><td>征询</td><td>被安排的人给出结构化的反应</td><td>接受讨价、换人、还是强制执行</td></tr>
<tr><td>执行</td><td>人走过去、等待、干活。有路途事件</td><td>要不要为省时间承担风险</td></tr>
<tr><td>配给</td><td>每人领一份。有人可能领不到</td><td>平均分、按绩效、还是按需</td></tr>
<tr><td>登记</td><td>把库存写进账</td><td>如实登记、还是让账好看</td></tr>
<tr><td>结算</td><td>吃、喝、病情、死亡</td><td>（无决定，只有后果）</td></tr>
<tr><td>报告</td><td>行政、在场者、值班记录各说一遍</td><td>（无决定，只有阅读）</td></tr>
</table>

<h2>五、终局</h2>
<div class="card">
<p><b>班次结束不是一个分数。</b></p>
<p>终局给三段结论，每段有署名，也标出它覆盖不到哪里：</p>
<table>
<tr><th>段落</th><th>谁说的</th><th>覆盖不到</th></tr>
<tr><td>职称与身份</td><td>档案结论</td><td>只覆盖写进档案的部分</td></tr>
<tr><td>互助与社区</td><td>在场者的版本</td><td>只覆盖他看见的那几个人</td></tr>
<tr><td>记录与责任</td><td>值班记录的版本</td><td>只覆盖记录时点在场的动作</td></tr>
</table>
<p>死亡是真的。如果有人死了，终局会写出来，并且每一例都带决定性环节与责任来源。</p>
<p class="note">「必然破灭的是职称评审可以证明你是谁」——这句话保留，但它不是全知总结，是这份档案自己的立场。</p>
</div>

<h2>六、玩家能做什么、不能做什么</h2>
<div class="grid2">
<div class="card">
<h4>能</h4>
<ul>
<li>安排采集任务（人、地点、物品、容量）</li>
<li>定存储规则（什么放哪、谁可以取）</li>
<li>分配与配给（平均、按绩效、按需）</li>
<li>封锁与征用（关掉一个房间、征用私人物品）</li>
<li>登记与不登记</li>
<li>强制指派（有代价）</li>
</ul>
</div>
<div class="card">
<h4>不能</h4>
<ul>
<li>替居民干活</li>
<li>知道他们的诊断</li>
<li>让所有人满意</li>
<li>保证没有人死</li>
<li>看到一个"客观真相"</li>
<li>撤销已经发生的死亡</li>
</ul>
</div>
</div>

<h2>七、节奏</h2>
<table>
<tr><th>阶段</th><th>时长</th><th>玩家在做什么</th></tr>
<tr><td>入局</td><td>标题 → 剧本 → 捏人 → 进楼</td><td>选班次、看名单、微调</td></tr>
<tr><td>第一班</td><td>3 段</td><td>学规则、建立第一版排班、发现账实不符</td></tr>
<tr><td>第二班</td><td>3 段</td><td>处理短缺、面对拒绝、第一次可能的死亡</td></tr>
<tr><td>第三班</td><td>3 段</td><td>交班压力、终局前的取舍</td></tr>
<tr><td>终局</td><td>—</td><td>读三段带署名的结论</td></tr>
</table>

<h2>八、这个游戏不做什么</h2>
<div class="warn">
<ul>
<li><b>不做道德评分。</b>没有"好结局"和"坏结局"，只有不同位置的结论。</li>
<li><b>不做全知视角。</b>玩家看到的永远是有立场的信息。</li>
<li><b>不做诊断展示。</b>精神状态只以可观察行为出现，诊断词永不显示。</li>
<li><b>不做爽感循环。</b>没有升级打怪，只有技能缓慢积累与人的消耗。</li>
</ul>
</div>
"""

write("plan.html", "策划案", PLAN)


SYSTEMS = """
<h1>系统与数值</h1>
<div class="lede">这里的数字都是当前代码里的真实参数，不是理想值。</div>

<h2>一、技能成长</h2>
<p>六项技能，每项 0–100，五级。做对应任务涨熟练度，久不做退化。</p>
<table>
<tr><th>等级</th><th>门槛</th><th>说明</th><th>产出倍率</th><th>失误率</th><th>接受度加成</th></tr>
<tr><td>生手</td><td>0</td><td>要人带，容易出错</td><td>0.55×</td><td>22%</td><td>+0%</td></tr>
<tr><td>上手</td><td>20</td><td>能做，慢</td><td>0.73×</td><td>18%</td><td>+4%</td></tr>
<tr><td>熟手</td><td>40</td><td>能独立做</td><td>0.91×</td><td>14%</td><td>+9%</td></tr>
<tr><td>老手</td><td>65</td><td>做得快，能教人</td><td>1.14×</td><td>8%</td><td>+14%</td></tr>
<tr><td>行家</td><td>85</td><td>别人来问他</td><td>1.32×</td><td>4%</td><td>+19%</td></tr>
</table>

<h3>成长公式</h3>
<pre><code>单次增益 = 2.4 × clamp(时长/2, 0.5, 2.0) × (0.35 + 0.65 × 剩余空间)</code></pre>
<p>剩余空间 = (100 − 当前熟练度) / 100。越接近满级涨得越慢。</p>

<h3>退化</h3>
<pre><code>超过 6 小时没碰这项技能，每小时退化 0.06</code></pre>

<h3>初始值</h3>
<table>
<tr><th>类型</th><th>初始熟练度</th></tr>
<tr><td>专长技能（每人 1–2 项）</td><td>35–60</td></tr>
<tr><td>非专长技能</td><td>0–15</td></tr>
</table>

<h2>二、角色目标</h2>
<p>每人抽 1–2 个，目标难度按 Seed 浮动 ±20%。</p>
<table>
<tr><th>目标 ID</th><th>文案</th><th>推进方式</th></tr>
<tr><td><code>save_rations</code></td><td>攒下足够的份额</td><td>做配给/供水任务时推进</td></tr>
<tr><td><code>learn_skill</code></td><td>把手上的活练到熟手</td><td>做自己的专长任务时推进</td></tr>
<tr><td><code>keep_person</code></td><td>保住一个人不被调走</td><td>关系事件</td></tr>
<tr><td><code>finish_records</code></td><td>把积压的记录补齐</td><td>做档案任务时推进</td></tr>
<tr><td><code>avoid_force</code></td><td>这个班次不被强制执行一次</td><td>不被强制即保持</td></tr>
<tr><td><code>hold_shift</code></td><td>活着交完这一班</td><td>存活</td></tr>
<tr><td><code>teach_one</code></td><td>教会一个人做自己的活</td><td>带人</td></tr>
</table>

<h2>三、排班权重</h2>
<div class="card">
<p class="big"><b>匹配分 = 技能×0.42 + 目标×0.20 + 疲劳×0.18 + 意愿×0.12 + 重复×0.08</b></p>
</div>
<table>
<tr><th>因子</th><th>权重</th><th>怎么算</th></tr>
<tr><td>技能</td><td>0.42</td><td>该任务熟练度 / 100</td></tr>
<tr><td>目标</td><td>0.20</td><td>任务能否推进他的目标（0–0.8）</td></tr>
<tr><td>疲劳</td><td>0.18</td><td>1 − 疲劳/100</td></tr>
<tr><td>意愿</td><td>0.12</td><td>偏好匹配 +0.25~0.3；边界冲突 −0.3~0.35</td></tr>
<tr><td>重复</td><td>0.08</td><td>与上次同任务 0.35；不同 0.75；上次休息 0.9</td></tr>
</table>

<h3>岗位容量</h3>
<table>
<tr><th>岗位</th><th>容量</th></tr>
<tr><td>配给 / 供水 / 维护 / 档案 / 照料</td><td>各 2 人</td></tr>
<tr><td>通讯</td><td>1 人</td></tr>
</table>
<p>匹配分低于 0.30 的人去休息。</p>

<h2>四、排班反馈</h2>
<table>
<tr><th>结果</th><th>触发条件</th><th>例子</th></tr>
<tr><td><b>接受</b></td><td>匹配分 ≥ 0.62，或 0.45–0.62 且不累不抵触</td><td>「份我数得清。」</td></tr>
<tr><td><b>讨价</b></td><td>0.45–0.62 且疲劳 > 65 或意愿 < 0.4</td><td>「这活我接，但你得让我下一段歇着。」</td></tr>
<tr><td><b>拒绝</b></td><td>< 0.45 且信任 < 35 或身体撑不住</td><td>「我不干。你要记就记。」</td></tr>
<tr><td><b>被强制</b></td><td>拒绝 + 玩家用强制指派</td><td>「……行。」</td></tr>
</table>
<p class="note">接口层现在是本地规则。<code>role_director.feedback_for</code> 是可替换入口，接模型时协议不变，一次只问一个人。</p>

<h2>五、资源与变质</h2>
<table>
<tr><th>品类</th><th>变质率（每小时）</th><th>单件重量</th></tr>
<tr><td>即食餐食</td><td>2.0%</td><td>0.6 kg</td></tr>
<tr><td>加工食品</td><td>0.6%</td><td>0.5 kg</td></tr>
<tr><td>待加工食材</td><td>4.5%</td><td>1.2 kg</td></tr>
<tr><td>零件 / 滤材 / 工具</td><td>0%</td><td>2.0 / 0.8 / 1.5 kg</td></tr>
</table>

<h3>投放</h3>
<p>按房间类型加权 + Seed 随机。堆数 = 房间面积 / 14 + 随机 0–1，上限 6 堆。每堆数量 1–12。</p>
<table>
<tr><th>房间</th><th>主要投放</th></tr>
<tr><td>餐厨</td><td>食材 6 / 加工食品 3 / 即食 2 / 滤材 1</td></tr>
<tr><td>储物</td><td>零件 4 / 工具 3 / 滤材 2</td></tr>
<tr><td>维护</td><td>零件 6 / 工具 4 / 滤材 3</td></tr>
<tr><td>档案</td><td>工具 2 / 滤材 1</td></tr>
</table>

<h3>采集</h3>
<pre><code>携带容量 8 kg
plan_collection → execute_collection(hours, risk)
按新鲜度升序优先取（老的先用）
路途事件：争抢 / 洒落 / 延误 / 途中变质（风险越高越容易）</code></pre>

<h2>六、生存与死亡</h2>
<table>
<tr><th>项</th><th>值</th></tr>
<tr><td>每段需求</td><td>1 食物 + 1 水</td></tr>
<tr><td>健康上限</td><td>100</td></tr>
<tr><td>病弱阈值</td><td>45</td></tr>
<tr><td>危重阈值</td><td>18</td></tr>
<tr><td>死亡阈值</td><td>0</td></tr>
</table>
<h3>健康变化</h3>
<pre><code>短缺：−8 × 缺口 − 疲劳/12
病中：−4 / 段
健康：+2 / 段（自愈上限 100）</code></pre>
<p>死亡记录带：<code>cause_chain</code> / <code>decisive_stage</code> / <code>who_decided</code> / <code>turn</code>。</p>

<h2>七、心理与隐藏层</h2>
<table>
<tr><th>层</th><th>门槛</th><th>看到什么</th></tr>
<tr><td>第 1 层</td><td>默认</td><td>出勤、完成次数、最后动作</td></tr>
<tr><td>第 2 层</td><td>同类异常 ≥ 3 次</td><td>一句可观察描述（不带病因）</td></tr>
<tr><td>第 3 层</td><td>≥ 8 次</td><td>更多描述（仍不带病因）</td></tr>
</table>
<p>内部数据有 8 种状况 × 13 种防御机制。<code>sanitize()</code> 强制过滤 18 个诊断词。</p>

<h2>八、发言人系统</h2>
<p>8 组双说法，同一件事两套词并排。</p>
<table>
<tr><th>事实</th><th>行政的说法</th><th>在场者的说法</th></tr>
<tr><td>外部评定</td><td>评审</td><td>上面来查</td></tr>
<tr><td>可用份额</td><td>编制与配额</td><td>名额</td></tr>
<tr><td>限制接触</td><td>隔离观察</td><td>关起来</td></tr>
<tr><td>扣减份额</td><td>配给调整</td><td>少给饭</td></tr>
<tr><td>写进档案</td><td>归档</td><td>被写进去</td></tr>
<tr><td>有人死亡</td><td>减员</td><td>死了一个人</td></tr>
<tr><td>完成工作</td><td>产出</td><td>干活</td></tr>
<tr><td>物资不足</td><td>供给缺口</td><td>不够吃</td></tr>
</table>

<h2>九、PCG 骨架</h2>
<table>
<tr><th>项</th><th>值</th></tr>
<tr><td>层数</td><td>2</td></tr>
<tr><td>组团数</td><td>3–5（Seed 决定）</td></tr>
<tr><td>大房</td><td>60–100 m²</td></tr>
<tr><td>中房</td><td>25–40 m²</td></tr>
<tr><td>小房</td><td>12–18 m²</td></tr>
<tr><td>私室</td><td>4×4.5 m，8 间</td></tr>
<tr><td>前厅</td><td>10×5.5 m，4 间</td></tr>
<tr><td>房间深度</td><td>3.5–6.5 m，逐房独立随机</td></tr>
</table>
<p>200 Seed 实测：组团分布 3 团 51 / 4 团 88 / 5 团 61，双路独立性 200/200。</p>
"""

write("systems.html", "系统与数值", SYSTEMS)


FLOW = """
<h1>流程与页面原型</h1>
<div class="lede">从标题到终局的完整链路。截图来自实机渲染，不是概念稿。</div>

<h2>一、完整流程</h2>
<div class="flow">
<div class="step"><b>1</b>标题页<br><span style="color:#7f9390">列出剧本</span></div>
<div class="step"><b>2</b>选剧本<br><span style="color:#7f9390">人数/物资/目标</span></div>
<div class="step"><b>3</b>捏人<br><span style="color:#7f9390">名单+3D预览</span></div>
<div class="step"><b>4</b>进楼<br><span style="color:#7f9390">entrance节点</span></div>
<div class="step"><b>5</b>第一班<br><span style="color:#7f9390">3段</span></div>
<div class="step"><b>6</b>第二班<br><span style="color:#7f9390">3段</span></div>
<div class="step"><b>7</b>第三班<br><span style="color:#7f9390">3段</span></div>
<div class="step"><b>8</b>终局<br><span style="color:#7f9390">三段署名</span></div>
</div>

<h2>二、标题页 → 选剧本</h2>
<div class="card">
<img src="../screenshots_v0.4/entry/title_selected.png" style="width:100%;border:1px solid #24343a;border-radius:6px">
<p style="color:#7f9390;font-size:14px">左：剧本列表（自动扫描 data/scenarios/）。右：选中剧本的详情——人数、起始物资、目标、讲解员事件强度。</p>
</div>

<h3>标注</h3>
<table>
<tr><th>区域</th><th>内容</th><th>状态</th></tr>
<tr><td>左侧列表</td><td>每个剧本一行：名称、人数、目标数</td><td><span class="tag t-done">已实现</span></td></tr>
<tr><td>右侧详情</td><td>摘要、人数、7 类物资、3 个目标（实心=可见/空心=隐藏）、讲解员参数</td><td><span class="tag t-done">已实现</span></td></tr>
<tr><td>底部按钮</td><td>「接这个班次 →」/「离开」</td><td><span class="tag t-done">已实现</span></td></tr>
</table>

<h2>三、捏人界面</h2>
<div class="card">
<img src="../screenshots_v0.4/entry/creator_default.png" style="width:100%;border:1px solid #24343a;border-radius:6px">
<p style="color:#7f9390;font-size:14px">左：名单（只有名字，无人种标签）。中：可旋转的 3D 体素预览。右：三层称号、呼号、技能、目标、可观察行为。</p>
</div>

<h3>标注</h3>
<table>
<tr><th>区域</th><th>内容</th><th>状态</th></tr>
<tr><td>名单</td><td>姓名，点击切换</td><td><span class="tag t-done">已实现</span></td></tr>
<tr><td>3D 预览</td><td>左键旋转、滚轮缩放。全身分块：头/躯干/四肢/姿态/衣物/配件</td><td><span class="tag t-done">已实现</span></td></tr>
<tr><td>称号</td><td>三层：体制内 / 同伴 / 正式</td><td><span class="tag t-done">已实现</span></td></tr>
<tr><td>技能</td><td>进度条 + 等级 + 距下一级</td><td><span class="tag t-done">已实现</span></td></tr>
<tr><td>目标</td><td>可量化目标与进度</td><td><span class="tag t-done">已实现</span></td></tr>
<tr><td>可观察行为</td><td>只写看得见的，不写诊断</td><td><span class="tag t-done">已实现</span></td></tr>
<tr><td>底部微调</td><td>改名 / 换人 / 换外观 / 换侧写 / 全班重抽</td><td><span class="tag t-done">已实现</span></td></tr>
</table>

<h3>体素角色（四个不同角色）</h3>
<div class="grid2">
<img src="../screenshots_v0.4/entry/avatar_01.png" style="width:100%;border:1px solid #24343a;border-radius:6px">
<img src="../screenshots_v0.4/entry/avatar_02.png" style="width:100%;border:1px solid #24343a;border-radius:6px">
</div>

<h2>四、双层 PCG 灰盒</h2>
<div class="card">
<img src="../screenshots_v0.4/graybox_voxel/graybox_voxel_floor1.png" style="width:100%;border:1px solid #24343a;border-radius:6px">
<p style="color:#7f9390;font-size:14px">一层：货架式分带。lane → rowA → cross → rowB。家具按房间类型逐块拼出来。</p>
</div>
<div class="grid2">
<img src="../screenshots_v0.4/graybox_voxel/graybox_voxel_floor2.png" style="width:100%;border:1px solid #24343a;border-radius:6px">
<img src="../screenshots_v0.4/graybox_voxel/graybox_voxel_cutaway.png" style="width:100%;border:1px solid #24343a;border-radius:6px">
</div>
<p style="color:#7f9390;font-size:14px">左：二层（外周环廊 + 四个私域单元）。右：双层剖切。</p>

<h2>五、主流程界面</h2>
<div class="card">
<img src="../screenshots_v0.4/main/report_pair.png" style="width:100%;border:1px solid #24343a;border-radius:6px">
<p style="color:#7f9390;font-size:14px">报告详情：同一件事的两种说法并排。上面是行政的说法，下面是在场者的说法，中间有分隔线。</p>
</div>
<div class="card">
<img src="../screenshots_v0.4/main/ending_attributed.png" style="width:100%;border:1px solid #24343a;border-radius:6px">
<p style="color:#7f9390;font-size:14px">终局：三段结论各有署名，每段标注「这句话覆盖不到：……」。</p>
</div>

<h2>六、界面清单与状态</h2>
<table>
<tr><th>界面</th><th>内容</th><th>状态</th></tr>
<tr><td>标题页</td><td>剧本列表 + 详情 + 进入</td><td><span class="tag t-done">已实现</span></td></tr>
<tr><td>捏人页</td><td>名单 + 3D 预览 + 微调</td><td><span class="tag t-done">已实现</span></td></tr>
<tr><td>主流程</td><td>场景 + 人物卡片 + 资源栏 + 报告</td><td><span class="tag t-done">已实现</span></td></tr>
<tr><td>排班预览</td><td>每人匹配分 + 权重拆解 + 技能条</td><td><span class="tag t-done">已实现</span></td></tr>
<tr><td>报告详情</td><td>双说法并排 + 署名 + 覆盖边界</td><td><span class="tag t-done">已实现</span></td></tr>
<tr><td>终局</td><td>三段署名 + 独立轴 + 死亡记录</td><td><span class="tag t-done">已实现</span></td></tr>
<tr><td>灰盒</td><td>双层切换 + 路线 + 权限覆盖 + 改造草案</td><td><span class="tag t-done">已实现</span></td></tr>
<tr><td>资产图鉴</td><td>19 类 × 4 角度</td><td><span class="tag t-done">已实现</span></td></tr>
<tr><td><b>采集任务面板</b></td><td>选人 + 选区 + 选物 + 容量预览</td><td><span class="tag t-none">没做</span></td></tr>
<tr><td><b>库存盘点面板</b></td><td>账实对照 + 差异原因</td><td><span class="tag t-none">没做</span></td></tr>
<tr><td><b>外部区域</b></td><td>外出场景 + 回来</td><td><span class="tag t-none">没做</span></td></tr>
<tr><td><b>模型对话</b></td><td>单人小模型实时反馈</td><td><span class="tag t-none">没做</span></td></tr>
</table>

<h2>七、操作路径</h2>
<pre><code>Web：  index.html                        入局链
       index.html?mode=graybox          双层灰盒
       assets.html                      资产图鉴
       guide.html                       操作指引

Windows：
       SHIFT.exe                        入局链
       SHIFT.exe -- --room-graph-graybox 灰盒
       SHIFT.exe -- --skip-entry         跳过入局（调试）</code></pre>
"""

write("flow.html", "流程与原型", FLOW)


STATUS = """
<h1>实现状态</h1>
<div class="lede">四档状态 + 证据。这是验收用的那一页。</div>

<div class="card">
<h4>四档定义</h4>
<table>
<tr><td><span class="tag t-done">已实现并验证</span></td><td>有代码、有界面、有自动化测试，测试通过</td></tr>
<tr><td><span class="tag t-ui">已实现未接UI</span></td><td>数据和逻辑在跑，但玩家在界面上看不到</td></tr>
<tr><td><span class="tag t-data">只有数据层</span></td><td>有数据文件或工具函数，没有接入流程</td></tr>
<tr><td><span class="tag t-none">完全没做</span></td><td>没有代码</td></tr>
</table>
</div>

<h2>一、按系统</h2>
<table>
<tr><th style="width:150px">系统</th><th style="width:130px">状态</th><th>证据</th></tr>
<tr><td>PCG 骨架生成</td><td><span class="tag t-done">已实现并验证</span></td><td>200 Seed 扫描 200/0；双路独立 200/200；房间深度逐房随机 3.5–6.5m</td></tr>
<tr><td>房间图验证器</td><td><span class="tag t-done">已实现并验证</span></td><td>room_graph_probe 129/0</td></tr>
<tr><td>体素家具（7 类）</td><td><span class="tag t-done">已实现并验证</span></td><td>每件 31–35 块；asset_library_probe 78/0；已接进灰盒</td></tr>
<tr><td>体素构件（6 类）</td><td><span class="tag t-ui">已实现未接UI</span></td><td>门框/窗/楼梯/吊灯/管道/通风口已建模并渲染，<b>未放进灰盒场景</b></td></tr>
<tr><td>生活杂物（6 种）</td><td><span class="tag t-ui">已实现未接UI</span></td><td>6 种已建模，<b>未作为资源点摆进房间</b></td></tr>
<tr><td>资产图鉴</td><td><span class="tag t-done">已实现并验证</span></td><td>76 张实机渲染图（19×4）</td></tr>
<tr><td>剧本系统</td><td><span class="tag t-done">已实现并验证</span></td><td>3 个 JSON 自动扫描；entry_chain_probe 40/0</td></tr>
<tr><td>姓名包</td><td><span class="tag t-done">已实现并验证</span></td><td>4 个文化包自动扫描；三层称号；8 人无重名</td></tr>
<tr><td>角色生成</td><td><span class="tag t-done">已实现并验证</span></td><td>46 项探针覆盖；全身分块 8 槽位</td></tr>
<tr><td>技能成长</td><td><span class="tag t-ui">已实现未接UI</span></td><td>6 技能 × 5 级、练习/退化、产出/失误率；<b>角色面板已接，排班预览已接，但没有独立的技能管理页</b></td></tr>
<tr><td>角色目标</td><td><span class="tag t-ui">已实现未接UI</span></td><td>7 种目标模板、进度可追踪；<b>只在角色面板显示，没有目标管理页</b></td></tr>
<tr><td>排班调度</td><td><span class="tag t-done">已实现并验证</span></td><td>5 因子加权、容量限制；8 人 6 岗位、7 人技能匹配</td></tr>
<tr><td>排班反馈</td><td><span class="tag t-done">已实现并验证</span></td><td>4 种结果 + 理由 + 表态；role_system_probe 44/0</td></tr>
<tr><td>模型接口层</td><td><span class="tag t-data">只有数据层</span></td><td><code>feedback_for</code> 可替换，现在走本地规则；<b>没有接任何模型</b></td></tr>
<tr><td>资源系统</td><td><span class="tag t-done">已实现并验证</span></td><td>40 堆/20 房间；逐堆变质；resource_probe 20/0</td></tr>
<tr><td>采集闭环</td><td><span class="tag t-data">只有数据层</span></td><td><code>plan_collection</code> 可用；<b>没有界面</b></td></tr>
<tr><td>生存与死亡</td><td><span class="tag t-done">已实现并验证</span></td><td>断供 6 人死亡、每例可追溯；closed_loop 17/0</td></tr>
<tr><td>心理隐藏层</td><td><span class="tag t-done">已实现并验证</span></td><td>3 层阈值；18 词过滤；observation_probe 17/0</td></tr>
<tr><td>发言人系统</td><td><span class="tag t-done">已实现并验证</span></td><td>8 组双说法；16 条报告全部署名；voice_probe 41/0</td></tr>
<tr><td>游戏感反馈</td><td><span class="tag t-ui">已实现未接UI</span></td><td>4 步反馈链 + 2 种脉冲；<b>数据在跑，动画未播</b></td></tr>
<tr><td>体素细节/磨损</td><td><span class="tag t-done">已实现并验证</span></td><td>倒角/缝线/5 材质族；voxel_detail_probe 20/0</td></tr>
<tr><td>PBR 贴图</td><td><span class="tag t-data">只有数据层</span></td><td>24 张程序化图存在；<b>未绑进灰盒</b></td></tr>
<tr><td>外部 PCG 区域</td><td><span class="tag t-none">完全没做</span></td><td>—</td></tr>
<tr><td>采集任务 UI</td><td><span class="tag t-none">完全没做</span></td><td>—</td></tr>
<tr><td>库存盘点 UI</td><td><span class="tag t-none">完全没做</span></td><td>—</td></tr>
<tr><td>模型实际接入</td><td><span class="tag t-none">完全没做</span></td><td>bailian_adapter.gd 存在但未接</td></tr>
</table>

<h2>二、统计</h2>
<div class="grid3">
<div class="kpi"><b>12</b><span>已实现并验证</span></div>
<div class="kpi"><b>5</b><span>已实现未接UI</span></div>
<div class="kpi"><b>4</b><span>只有数据层</span></div>
<div class="kpi"><b>4</b><span>完全没做</span></div>
</div>

<h2>三、测试证据</h2>
<table>
<tr><th>测试文件</th><th>断言数</th><th>结果</th><th>覆盖</th></tr>
<tr><td>asset_library_probe</td><td>78</td><td>0 失败</td><td>19 类资产的块数/尺寸/磨损</td></tr>
<tr><td>role_system_probe</td><td>44</td><td>0 失败</td><td>技能/目标/排班/反馈</td></tr>
<tr><td>observation_probe</td><td>17</td><td>0 失败</td><td>隐藏层与诊断词过滤</td></tr>
<tr><td>game_feel_probe</td><td>25</td><td>0 失败</td><td>反馈链完整性</td></tr>
<tr><td>closed_loop_probe</td><td>17</td><td>0 失败</td><td>断供→死亡→终局</td></tr>
<tr><td>test_runner</td><td>33</td><td>0 失败</td><td>v0.3 回归</td></tr>
<tr><td>v3_sweep</td><td>200</td><td>0 失败</td><td>PCG 多 Seed</td></tr>
<tr><td>entry_chain_probe</td><td>40</td><td>0 失败</td><td>剧本/姓名/角色/入口</td></tr>
<tr><td>entry_ui_probe</td><td>24</td><td>0 失败</td><td>标题页/捏人页实例化</td></tr>
<tr><td>voice_probe</td><td>41</td><td>0 失败</td><td>发言人系统</td></tr>
<tr><td>resource_probe</td><td>20</td><td>0 失败</td><td>资源投放/采集/变质</td></tr>
<tr><td>voxel_detail_probe</td><td>20</td><td>0 失败</td><td>体素细节与磨损</td></tr>
<tr><td>room_graph_probe</td><td>129</td><td>0 失败</td><td>房间图契约</td></tr>
<tr><td><b>合计</b></td><td><b>688</b></td><td><b>0</b></td><td></td></tr>
</table>

<h2>四、缺口清单（按影响排序）</h2>
<table>
<tr><th style="width:40px">#</th><th>缺口</th><th>影响</th><th>工作量估计</th></tr>
<tr><td>1</td><td><b>模型未接</b></td><td>角色反馈是固定规则，不是真反应</td><td>中（适配器已存在）</td></tr>
<tr><td>2</td><td><b>采集任务 UI 没做</b></td><td>玩家无法安排采集，资源只减不增</td><td>中</td></tr>
<tr><td>3</td><td><b>外部区域没做</b></td><td>世界只有一栋楼，没有"出去"</td><td>大</td></tr>
<tr><td>4</td><td><b>库存盘点 UI 没做</b></td><td>账实不符有数据但看不到对照</td><td>小</td></tr>
<tr><td>5</td><td>构件/杂物未进灰盒</td><td>图鉴有，场景里没有</td><td>小</td></tr>
<tr><td>6</td><td>游戏感动画未播</td><td>反馈数据有，画面没动</td><td>中</td></tr>
<tr><td>7</td><td>PBR 未绑</td><td>材质是纯色模拟</td><td>中</td></tr>
<tr><td>8</td><td>技能/目标无独立管理页</td><td>只能在角色面板看到</td><td>小</td></tr>
<tr><td>9</td><td>声音层完全没有</td><td>无环境音/脚步/门</td><td>大</td></tr>
</table>

<h2>五、这一轮修掉的问题</h2>
<div class="note">
<ul>
<li><b>资产图鉴缺图</b>：19 个分区只有 28 张图（解码器被 CRLF 卡住），已修成 76 张</li>
<li><b>技能面板永远显示「还没有记录」</b>：<code>visible_profile</code> 没有透出 <code>skills_detail</code></li>
<li><b>工厂角色缺字段</b>：<code>coping</code>/<code>institution_note</code> 缺失导致 <code>visible_profile</code> 返回空字典</li>
<li><b>全员死亡后流程卡死</b>：<code>execute</code> 返回 false，永远到不了终局</li>
<li><b>架高 1.95m 超规格</b>、<b>台只有 28 块</b>：已修正到 1.80m / 32 块</li>
</ul>
</div>

<h2>六、这一轮新增的可见性</h2>
<table>
<tr><th>项</th><th>之前</th><th>现在</th></tr>
<tr><td>技能等级</td><td>只有内部数据</td><td>角色面板显示进度条 + 等级名 + 距下一级还差多少</td></tr>
<tr><td>权重拆解</td><td>完全不可见</td><td>「排班预览」按钮：每人匹配分 + 5 因子分解 + 目标推进标注</td></tr>
<tr><td>角色目标</td><td>完全不可见</td><td>角色面板「他自己想要的」+ 进度</td></tr>
<tr><td>人种标签</td><td>名单上显示</td><td>已移除</td></tr>
</table>
"""

write("status.html", "实现状态", STATUS)




