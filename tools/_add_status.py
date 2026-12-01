from pathlib import Path
p = Path(r"D:\shift-pixel\tools\build_design_docs.py")
src = p.read_text(encoding="utf-8")

addition = r'''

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
'''
src = src.replace('write("flow.html", "流程与原型", FLOW)', 'write("flow.html", "流程与原型", FLOW)\n' + addition)
p.write_text(src, encoding="utf-8")
print("status page added")
