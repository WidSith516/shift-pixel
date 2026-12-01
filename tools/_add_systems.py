from pathlib import Path
p = Path(r"D:\shift-pixel\tools\build_design_docs.py")
src = p.read_text(encoding="utf-8")
addition = r'''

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
'''
src = src.replace('write("plan.html", "策划案", PLAN)', 'write("plan.html", "策划案", PLAN)\n' + addition)
p.write_text(src, encoding="utf-8")
print("systems page added")
