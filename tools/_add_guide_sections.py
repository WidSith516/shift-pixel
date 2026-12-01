from pathlib import Path
p = Path(r"D:\shift-pixel\deliverables\SHIFT_Web_v0.4\guide.html")
src = p.read_text(encoding="utf-8")
anchor = '<h2>五、剧本系统</h2>'
section = '''<h2>五、角色系统：技能、目标、排班</h2>

<div class="card">
<p class="big"><b>角色不是固定六个人。</b></p>
<p>名单由入局链产出，人数由剧本决定。界面上不再出现文化族/人种标签——只有名字。</p>
</div>

<h3>技能会成长</h3>
<p>六项技能（分饭 / 看水 / 修东西 / 记本子 / 照看人 / 跟外面说），每项有 0–100 熟练度，分五级：</p>
<table>
<tr><th>等级</th><th>门槛</th><th>意味着</th><th>产出倍率</th><th>失误率</th></tr>
<tr><td>生手</td><td>0</td><td>要人带，容易出错</td><td>0.55×</td><td>22%</td></tr>
<tr><td>上手</td><td>20</td><td>能做，慢</td><td>0.73×</td><td>18%</td></tr>
<tr><td>熟手</td><td>40</td><td>能独立做</td><td>0.91×</td><td>14%</td></tr>
<tr><td>老手</td><td>65</td><td>做得快，能教人</td><td>1.14×</td><td>8%</td></tr>
<tr><td>行家</td><td>85</td><td>别人来问他</td><td>1.32×</td><td>4%</td></tr>
</table>
<p>做对应任务涨熟练度（越接近满级涨得越慢），久不做会退化。角色面板显示进度条与「距下一级还差多少」。</p>

<h3>每个人有自己的目标</h3>
<p>每人抽 1–2 个可量化目标，比如「攒下足够的份额」「把手上的活练到熟手」「保住一个人不被调走」。目标影响他对排班的接受度，进度可见。</p>

<h3>排班不再轮转</h3>
<p>旧版按 <code>pattern[i % 6]</code> 顺序发任务，不看人。现在按加权调度：</p>
<table>
<tr><th>因素</th><th>权重</th></tr>
<tr><td>技能熟练度</td><td>0.42</td></tr>
<tr><td>能否推进他的目标</td><td>0.20</td></tr>
<tr><td>疲劳</td><td>0.18</td></tr>
<tr><td>意愿与边界</td><td>0.12</td></tr>
<tr><td>上次是否干同一件</td><td>0.08</td></tr>
</table>
<p>实测 8 人分到 6 类岗位，7 人技能匹配，不再出现全员轮同一套活。</p>

<h3>角色会对排班表示不满</h3>
<p>每人返回结构化反馈：<b>接受 / 讨价 / 拒绝 / 被强制</b>，附理由与一句表态。</p>
<table>
<tr><th>结果</th><th>例子</th></tr>
<tr><td>接受</td><td>「份我数得清。」</td></tr>
<tr><td>讨价</td><td>「这活我接，但你得让我下一段歇着。」</td></tr>
<tr><td>拒绝</td><td>「我不干。你要记就记。」</td></tr>
<tr><td>强制</td><td>「……行。」</td></tr>
</table>
<p>接口层现在走本地规则，接模型时替换 <code>role_director.feedback_for</code> 即可，协议不变。</p>

<h3>精神状态初期隐藏</h3>
<table>
<tr><th>层</th><th>看得到什么</th></tr>
<tr><td>第 1 层（默认）</td><td>只看出勤、完成次数、最后动作</td></tr>
<tr><td>第 2 层（同类异常 ≥3 次）</td><td>出现一句可观察描述，如「换班时间过了才到」</td></tr>
<tr><td>第 3 层（≥8 次）</td><td>描述更多，仍然不带病因</td></tr>
</table>
<p>诊断词（抑郁、焦虑、障碍、症状、创伤后应激……）任何层都不出现，且有 <code>sanitize()</code> 强制过滤。实测过滤后「他有抑郁障碍和创伤后应激」变成「他有……和…」。</p>

<h2>六、体素资产</h2>

<div class="card">
<p class="big"><b>7 类家具，每件 30+ 块，4 个角度。</b></p>
<p>完整图鉴：<a href="assets.html">assets.html</a></p>
</div>

<table>
<tr><th>资产</th><th>块数</th><th>组成</th></tr>
<tr><td>床</td><td>32</td><td>4 腿 / 双侧栏 6 / 床头 4 / 床尾 3 / 床垫 3 / 枕 2 / 毯 6 / 床下箱 2 / 接缝 2</td></tr>
<tr><td>桌</td><td>31</td><td>4 腿 / 桌面 6 / 边框 4 / 抽屉 5 / 抽屉面 3 / 横撑 2 / 桌下杂物 3 / 划痕 4</td></tr>
<tr><td>架</td><td>35</td><td>4 立柱 / 层板 5×3 / 背板 4 / 侧板 4 / 架上物品 8</td></tr>
<tr><td>台</td><td>32</td><td>台体 6 / 台面 4 / 前板 3 / 踢脚 2 / 抽屉 4 / 台面器物 8 / 磨损 3</td></tr>
<tr><td>柜</td><td>31</td><td>柜体 6 / 门 4 / 把手 4 / 顶板 2 / 底座 2 / 层板 3 / 锁 2 / 标签 2 / 门缝 6</td></tr>
<tr><td>凳</td><td>31</td><td>座面 4 / 4 腿 / 横撑 4 / 拼接 3 / 磨损 4 / 脚垫 4 / 铆钉 8</td></tr>
<tr><td>几</td><td>31</td><td>桌面 4 / 4 腿 / 撑 2 / 桌面物 6 / 磨损 3 / 拼接 4 / 脚垫 4 / 钉 4</td></tr>
</table>

<p><b>已接进 PCG 房间</b>：灰盒里每件家具按房间类型逐块拼出来，不再是统一色块。实测画面中同时出现 5 种家具材质色。</p>

<h2>七、游戏感：行动有反馈</h2>

<p>每次安排任务产生一串按时间排序的反馈：</p>
<table>
<tr><th>时刻</th><th>反馈</th><th>例子</th></tr>
<tr><td>0%</td><td>起身走向岗位</td><td>「老许 走向配给台」</td></tr>
<tr><td>12%</td><td>到达后等待</td><td>「老许 在等前面的人签收」</td></tr>
<tr><td>25%</td><td>工作中</td><td>「老许 在分」</td></tr>
<tr><td>100%</td><td>完成 / 失败</td><td>「老许 干完了」/「老许 只做了一半」</td></tr>
</table>
<p>另有短缺脉冲（屏幕边缘，强度按缺口算）与拒绝脉冲（「老许：我不干。」）。</p>

'''
if anchor in src:
    src = src.replace(anchor, section + anchor, 1)
    for a, b in [("<h2>五、剧本系统</h2>", "<h2>八、剧本系统</h2>"),
                 ("<h2>六、姓名包系统</h2>", "<h2>九、姓名包系统</h2>"),
                 ("<h2>七、体素角色</h2>", "<h2>十、体素角色</h2>"),
                 ("<h2>八、新骨架长什么样</h2>", "<h2>十一、新骨架长什么样</h2>"),
                 ("<h2>九、复验命令</h2>", "<h2>十二、复验命令</h2>"),
                 ("<h2>十、已知限制</h2>", "<h2>十三、已知限制</h2>")]:
        src = src.replace(a, b, 1)
    p.write_text(src, encoding="utf-8")
    print("guide sections added")
else:
    print("ANCHOR NOT FOUND")
