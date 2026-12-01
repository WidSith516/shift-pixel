# SHIFT · 交班之后 — 体素审阅版 0.2

## 第二阶段双层PCG灰盒预览（独立，不替换v0.3）

- 独立入口：`room_graph_graybox_runner.tscn`（项目主入口仍为 `main.tscn`，未修改）；运行后是双层8人/20主要房/8私室/4门槛前厅的灰盒预览，v0.3六人单层模拟保持不动。
- Seed清单契约：见仓库 `deliverables/SHIFT_第二阶段PCG图数据契约_v0.2.json`（`SHIFT-room-graph-v2`，生成器 `room-graph-v2.1`）。
- 预览操作：Seed 重抽、一层/二层/双层剖切、公共路线叠加、私域/权限覆盖、改造草案（不提交）、导出 Seed JSON。
- 无窗属性探针（129 项）：

```powershell
& 'D:\saint_ruin\tools\godot\godot_console.exe' --headless --path 'D:\shift-pixel\prototype' --script res://tests/room_graph_probe.gd
```

- 多 Seed 属性扫描（300 Seed）：

```powershell
& 'D:\saint_ruin\tools\godot\godot_console.exe' --headless --path 'D:\shift-pixel\prototype' --script res://tests/phase2_property_sweep.gd
```

- 当前灰盒入口仍未设为正式主入口；`SHIFT_Windows_v0.4/SHIFT.exe -- --room-graph-graybox` 可直达。完整验收见 `deliverables/SHIFT_第二阶段灰盒交付说明_v0.2.md`。

## Windows 独立运行

解压 `deliverables/SHIFT_Windows_v0.2.zip`，保持目录中的 `SHIFT.exe` 与 `SHIFT.pck` 同目录，双击 `SHIFT.exe`。此包已在当前 Windows/Godot 4.7.2 runtime 上启动并通过独立 smoke 测试。不要将 PCK 与 exe 分开。

- **F6**：全屏基地空间 / PBR 材质审阅（或使用游戏内按钮）
- **F7**：参考图片审阅（六张非表情候选，原图不自动作为游戏贴图；或使用游戏内按钮）
- 棋盘：逐居民安排岗位、传达方式、窗口、配给、档案/限期隔离；执行段不播放全知模拟
- 保存/继续：本流程内存档
- 新Seed：开新生态，不继承旧进度

目录里另有独立离线审阅页 `SHIFT_资产与实机目视确认.html`，带六张候选图、筛选说明和可下载确认 JSON。偏好只保存在本地浏览器或用户下载文件，不上传。

## 环境限制

- 该运行会话的沙盒曾阻止创建 Godot 的 `.godot`/用户日志缓存目录；源码与导出的 Windows 独立版仍可运行和保存。
- 当前虚拟显示环境的 Vulkan/Forward+ 初始化失败，导出版明确使用 OpenGL Compatibility；在真实物理屏幕/显卡上显示细节可能不同。

`prototype/project.godot` 可由 Godot 4.7.2 打开；主脚本为 GDScript，无第三方插件。工程启动会自己读取 PNG buffer 创建 ImageTexture，不依赖 Godot 编辑器导入的 .godot 缓存。

### 项目回归

```powershell
& 'D:\saint_ruin\tools\godot\godot_console.exe' --headless --path 'D:\shift-pixel\prototype' --script res://tests/test_runner.gd
```

预期 `32 PASS / 0 FAIL`。

### Windows 独立版端到端 smoke test

```powershell
# v0.3 默认入口（六人单层）
& 'D:\shift-pixel\deliverables\SHIFT_Windows_v0.4\SHIFT.exe' --headless -- --smoke-v3
# 第二阶段灰盒入口（8人/20房/双层）
& 'D:\shift-pixel\deliverables\SHIFT_Windows_v0.4\SHIFT.exe' --headless -- --room-graph-graybox --smoke-graybox
```

v0.3 入口的 40 项验收见 `deliverables/SHIFT_Windows_v0.4/smoke_v3.log`；灰盒入口的 `GRAYBOX_ACCEPT_JSON` 见 `deliverables/log_phase2/packaged_graybox_smoke.log`。原始的 `deliverables/SHIFT_Windows_v0.3/` 未改动，PCK SHA-256 仍为 `449d8e61…58c5`。

## 现在体素如何生成

- **不是图片转体素：**输入图片不被算法扫成地形；聊天原图不会进入运行场景。
- **不是自由拆建：**地点、房间与物件由 GDScript 的离散空间模块拼装。
- **核心流程：**模拟状态 → 空间区块位置 → 0.5 世界单位网格坐标 → 共用倒角立方体 `ArrayMesh` → 按材质分桶 `MultiMesh` → 库存/人物/锁门灯按段末状态绘制。
- 目前有六类空间、体素风家具/档案柜/设备/隔离设施、六名简单人物剪影。对玩家开放的世界编辑是排班、配给和权限，不是编辑体素。
- 用户可目视的样场入口：F6 的“8材质统一灯光样场”和基地状态切片。

## 材质生成及渲染规格

`generate_pbr_materials.py` 使用确定性程序规则，生成8族、每族256×256的 Albedo/Normal/ORM，共24张 PNG。没有采样源图，也没有外部纹理；图案由噪声、网格接缝、细孔/刷痕、布纹等数学模式生成。ORM 通道为 R=AO、G=粗糙度、B=金属度。

运行期材质使用 triplanar 投影，绑定法线、粗糙度、金属度和 AO 贴图。0.022 世界单位平面 bevel；所有色材共享倒角 mesh，并按材质 MultiMesh batching。Compatibility 渲染路径实机预览已测；灯光使用中性/暖 Key、低能量冷 Fill、局部室内光、Filmic tone mapping、MSAA 与稀薄高度雾。

**高保真目标仍需用户签核。**现有材质足以比较差异和读空间，但角色/道具仍为程序占位，贴图细节与技术美术验证处在 prototype 阶段。特别需你确认：明暗、墙面绿灰/地坪色、钢反射、纸布差异、倒角半径、成人身材比例、人物衣着/岗位工具、空间层次及材质磨损使用逻辑。

Forward+ 在当前虚拟显卡窗口环境无法初始化 Vulkan，因此交付构建指定 OpenGL Compatibility；不能声称已验证 Forward+ SSAO、Vulkan、烘焙GI或最终量产效果。

## 图片筛选结论

33个MHT嵌入附件中，当前视觉筛选把18张表情包/贴纸/吉祥物反应图排除，把1张16×16聊天系统状态图标排除；1张私密会议二维码在游戏参考页中隐藏；3张第三方游戏宣传海报不导入、不临摹；4张文字截图只作文本语境而非美术资产。另有1个聊天图片引用缺少原附件，不推测其内容。

6张候选图片（含R04像素肖像）仅拷贝到 `art/review/` 审阅目录并由参考审阅页显示，未用作基地或人物材质；六项用途均待用户确认。所有确认默认 `original_asset_approved=false`。若你在 HTML 页面批准“图谱/时序/灰阶”等抽象设计维度，程序只写进本地 JSON，不代表授权复制原图。

## 资产生产管线

1. 你目视确认六张候选中可借鉴的具体维度，排除表情包和未授权第三方作品。
2. 生成新的 style bible：构图、比例、材质语汇、色彩编码、光照和风险表现。
3. 制作原创/获授权的角色表、模块模型和材质样球，继续由你目视签核。
4. 替换 `world_view.gd` 的程序模块/材质族；simulation schema 保持不变。
5. 用固定Seed的场景截图比较 before/after，记录审美确认、色盲冗余、帧时间与显存预算。
