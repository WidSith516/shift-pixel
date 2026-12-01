# 《耗竭线》个体优先 UX 与角色操作轮盘 v0.1

**状态：** 个体优先 UX、头像、两级拖拽环与饮水三段内容弧线已落地；自动回归通过，等待真实人工试玩确认。  
**约束：** 普通画面不承担教程讲义；居民是主要交互对象；数量、结果和来源必须来自权威模拟状态。

## 1. 已确认方向

- 主视角：**现场 + 居民检查器**；居民成为选择、观察行动、安排与记录的主要入口。
- 头像：既有 avatar 数据生成轻量 2D 像素头肩像；不编码疲劳、信任、诊断或隐藏心理状态。
- 常驻信息：危急饮水/餐食、病弱、死亡、未满足供给仍显眼；一般事件/关系/经济汇总进入“班次概况”。
- 教学：取消常驻解释条；首次进入和侧栏“操作指南”使用可重进的截图播放器；实际操作由真实控件推进教程。
- 首个内容闭环：`intake_emergency` 一个场景、连续三段、饮水不足；玩家同时处理当下分配与后续供水修复。

## 2. 当前 UI 与系统边界

| 表面 | 真实操作 | 边界 |
|---|---|---|
| 居民名单 | 选择、跨层聚焦、打开角色环 | 名单头像只表达身份外观和当前可观察行动 |
| 一级角色环 | 跟随、安排、居民记录、正式访谈 | 访谈受实际房间、门禁、阶段、工时约束 |
| 二级行为环 | 从居民中心拖向安排，再拖到已有任务 | 只显示当前按决策层合法的任务；技能不足是可能失败，不是硬禁用 |
| 任务提交 | 松开任务扇区后写入该居民安排 | 回顾/执行/隔离或无可用任务时不可提交 |
| 拖拽取消 | 松在中心/空白或按 Esc | 不写入任务；二级环收起 |
| 调度 | 由居民记录进入调度，再改领取窗口 | 领取窗口仍是全局段级选项，不伪装成单人任务 |
| 现场执行 | 真实路径、等待、阻挡、完成、未完成 | 结算由 `sim` 权威账本驱动 |
| 事件/报告 | 读逐人送达、观察、本人和机构来源 | 不把观察改写为居民原话 |

## 3. 两级拖拽环

- `resident_action_wheel.gd`：一级环围绕投影角色；拖到“安排”展开二级任务环。
- 二级任务使用 `sim.available_assignment_tasks()` 过滤，依据居民状态、规划阶段、隔离、死亡和决策层硬合法性；不可用任务不显示为可选行为。
- 拖拽时中心/指针旁显示当前任务完整名称；教程箭头跟随当前任务扇区。
- `live_world.gd`：真实鼠标按下角色、移动、松开和 Esc 取消进入同一手势链；普通点击仍能选择角色，右键仍能旋转现场。
- `game_shell.gd`：任务提交写入 `board.assignments`，刷新预览、教程和现场反馈；提交后关闭两级环。
- `resident_ux_probe.gd`：覆盖内部拖拽、真实场景 pointer press/motion/release、二级环、任务提交、取消、回顾禁用、楼层切换、重开与新局重建。

## 4. 单页操作指南与实际媒体

- 首次进入直接打开 Guide；左侧“操作指南”可随时重开。
- Guide 自动轮播五帧：首班指南页、居民现场、一级环、二级行为环、提交现场；支持暂停、上一帧、下一帧、重做。
- 实际截图位于：
  - `prototype/data/ux_guide/guide_page.png`
  - `prototype/data/ux_guide/resident_scene.png`
  - `prototype/data/ux_guide/resident_wheel.png`
  - `prototype/data/ux_guide/resident_task_ring.png`
  - `prototype/data/ux_guide/resident_assign.png`
- Godot 原生实际运行录制：[`resident_ux_drag_guide_v2.avi`](<../../resident_ux_drag_guide_v2.avi>)。它是脚本驱动的实际运行帧，不是概念合成；系统级鼠标人工试玩仍需下一轮签核。

## 5. 饮水短缺三段闭环

### 第 1 段：当下送达

- 配送后写入每名居民的实际餐食/清水数量与失败原因。
- 对未完成领取者写入观察来源；不再伪造“居民本人说了什么”。
- `state.last_deliveries` 和 `survival.settle_segment()` 继续使用同一资源栈。

### 第 2 段：净水与维修

- 净水：消耗 `water_untreated + filter`，按真实资源转换生成 `water`。
- 维护：消耗维护件/现有配方，影响 `reliability` 和故障；没有投入不生成修复产出。
- 每名被安排到净水/维护的居民写入岗位观察回执，说明实际完成批次或未完成。

### 第 3 段：交接复核

- 再次记录逐人送达、净水批次、维护批次和未完成名单。
- `state.water_arc` 保存三段事实，供报告与下一班读取。
- `water_shortage_arc.gd` / `water_shortage_arc.json` 只选择节拍、返回事实来源 ID，不生成数量或动机。

## 6. 已实现文件

- `prototype/resident_portrait.gd`
- `prototype/resident_action_wheel.gd`
- `prototype/live_world.gd`
- `prototype/game_shell.gd`
- `prototype/sim.gd`
- `prototype/tutorial_flow.gd`
- `prototype/tutorial_overlay.gd`
- `prototype/data/localization/ui.csv`
- `prototype/water_shortage_arc.gd`
- `prototype/data/content/water_shortage_arc.json`
- `prototype/tests/resident_ux_probe.gd`
- `prototype/tests/water_arc_probe.gd`
- `prototype/tests/resident_guide_capture.gd`
- `prototype/tests/resident_guide_movie.gd`

## 7. 当前验收

- 居民 UX / 两级拖拽环：**37 PASS / 0 FAIL**（含真实 scene pointer press/motion/release、任务名称、任务合法性、取消和提交）。
- 饮水三段闭环：**15 PASS / 0 FAIL**。
- 资源权威：`resource_authority_probe` 8 PASS；部分配送 7 PASS；隔离配送 8 PASS；净水转换 8 PASS。
- 入局 UI：**37 PASS / 0 FAIL**。
- 事件 UI 与真实回应：**22 PASS / 0 FAIL**。
- 本地化：**17 PASS / 0 FAIL**。
- 核心模拟：**33 PASS / 0 FAIL**。
- 净水资源转换：**8 PASS / 0 FAIL**。
- Game shell `--check-only`：通过。

Godot 仍会输出当前环境的 `user://logs` 写入和根证书警告；不影响退出码与断言。

## 8. 仍未完成 / 不能宣称

- 目前尚未用真实人工鼠标在最终窗口完成一次完整三段试玩；自动 pointer 测试和脚本录制不能替代人工手感签核。
- 头像是稳定的像素身份图，不是完整 3D 表情或情绪反馈。
- 自由镜头遮挡尚未做射线检测；角色离开可见视口时环会隐藏。
- 居民仍是程序生成 + 真实事件锚点，不是固定的三段角色短篇。
- 饮水三段已将事实结果接到报告，但尚未新增专用三段 HUD/剧情页面；目前使用现场、事件和报告既有结构。
- 维护配方与资源字段仍有历史经济系统兼容层；本轮没有重构整个资源/存档架构。

## 9. 下一步对齐问题

1. 首次可玩闭环是否只要求“选人 → 拖拽任务 → 开始一段 → 看结果”，还是首段必须完成资源/调度/事件/报告四页？
2. 饮水三段是否要在首班只开放休息、配给、供水，维护到第二段再解锁？
3. 玩家是否应把任务直接拖向场景中的具体净水设备/房间，而不只是拖到行为环？
4. 人工试玩优先验收哪一项：入口节奏、居民行为反馈、拖拽手感，还是三段结果回读？
