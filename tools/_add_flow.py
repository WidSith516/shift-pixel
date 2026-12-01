from pathlib import Path
p = Path(r"D:\shift-pixel\tools\build_design_docs.py")
src = p.read_text(encoding="utf-8")

addition = r'''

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
'''
src = src.replace('write("systems.html", "系统与数值", SYSTEMS)', 'write("systems.html", "系统与数值", SYSTEMS)\n' + addition)
p.write_text(src, encoding="utf-8")
print("flow page added")
