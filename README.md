# SHIFT

一个关于「制度压力下的人如何互相协作、又如何互相误读」的写实向模拟游戏原型。
主体是 Godot 4.7 GDScript 原型；另有一份 TapTap Maker / UrhoX 的灰盒移植，用于目标引擎验证。

---

## GitHub 源码快照说明

本仓库是 `D:\shift-pixel` 工作区的**源码子集快照**（2026-12-02）：

| 纳入本仓库 | 说明 |
| --- | --- |
| `prototype/` | Godot 4.7.2 工程主体：玩法、22 段新手教学、3 个正式剧本、双语文案数据、导出预设 |
| `tools/` | 构建 / 导出 / 打补丁 / 自动化验证脚本（含 Web 分片打包与 Edge CDP 端到端脚本） |
| `docs/` | 设计与交付文档 |
| 根目录 `*.py` | 历史一次性修补脚本，保留可追溯 |

| 未纳入本仓库 | 原因 |
| --- | --- |
| `deliverables/`（Windows `.exe`/`.pck`、Web 包、截图、发布压缩包，约 53 GB） | 可再生产物，且单文件常超 100 MB |
| `research/`（约 27 GB）、`maker_project/`、`mht_assets/` | 大体积素材 / 另一引擎移植 / 参考资料 |
| `prototype/.godot/` | Godot 导入缓存，首次打开工程时自动重建 |

**从源码运行**（需要 Godot **4.7.2 standard，非 Mono**）：

```powershell
godot --path prototype                                             # 打开编辑器运行
godot --path prototype --headless --script res://tests/<probe>.gd # 跑单个探针
```

> 说明：下文原始 README 写于本地工作区语境，其中部分路径（如 `deliverables/...`）指向的
> 构建产物不在本仓库内，需要用本仓库的 `tools/` 脚本在本地重新生成。

---

## 现在能跑什么

| 入口 | 命令 | 你会看到 |
| --- | --- | --- |
| 主流程 | 双击 `deliverables/SHIFT_Windows_v0.4/SHIFT.exe` | 6 名居民 / 9 段 / 三页签（场景·人物·报告）/ 七个面板 |
| 灰盒（Godot） | 运行 `prototype/room_graph_graybox_runner.tscn` | 8 人 / 24 房 / 双层 PCG 建筑，可切层、看路线、看权限 |
| 灰盒（Maker） | 见 `docs/20-phase2/灰盒交付说明.md` §7 | 同一份房间图在 UrhoX 里渲染（本地，不联网） |
| Web | `deliverables/SHIFT_Web_v0.4/index.html` | 浏览器版 |

> **先读** [docs/00-status/现状与保真反馈.md](docs/00-status/现状与保真反馈.md)：
> 里面写清了哪些系统真的接进了玩法、哪些只是“有模块有测试但没人调用”。这份文件比任何宣传性描述都准。

---

## 构建与打包

### 前置

| 依赖 | 说明 |
| --- | --- |
| Godot 4.7.2 mono | 默认路径 `D:\saint_ruin\tools\godot\godot_console.exe`；换机器改脚本顶部变量或加进 PATH |
| Python 3 + Pillow | 打包脚本用 PIL 合成图与校验 PNG；`pip install pillow` |
| PowerShell 7 | 回归脚本 `tools/run_regression.ps1` |

> 所有命令都在仓库根目录执行（`D:\shift-pixel`）。

### 一条命令跑完整条流水线

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\build_all.ps1
```

它依次做：**烘焙 → 全量回归 → Windows 包 → Web 包 → 截图 → 打包摘要**，
任一步失败即中止并打印失败项。产物全部落在 `deliverables/` 下。

### 分步执行（调试时用）

```powershell
# 1) 烘焙角色资产：把 31 种发型 × 28 套服装 × 表情/体型烘焙成运行时库
python .\tools\bake_avatar.py
#    → prototype/data/avatar/baked_parts.json   （约 2.7 MB）

# 2) 全量回归：69 个探针，唯一验收口径
powershell -ExecutionPolicy Bypass -File .\tools\run_regression.ps1
#    → deliverables/regression/regression_summary.md
#    → 末行应为 “TOTAL: 69 tests, 1935 passes, 0 failures”

# 3) Windows 包
python .\tools\rebuild_windows_package.py
#    → deliverables/SHIFT_Windows_v0.4/SHIFT.exe （约 104 MB，含内置 smoke 自检）

# 4) Web 包
python .\tools\build_web_package.py
#    → deliverables/SHIFT_Web_v0.4/index.html

# 5) 截图（按组挑选，组名见 tools/capture_all.py 顶部）
python .\tools\capture_all.py poses head expr parts catalog
#    → deliverables/screenshots_v0.4/<group>/*.png

# 6) 分层图谱（文档页，内含 13 张图）
python .\tools\capture_strata.py
#    → deliverables/分层图谱.html
```

### 产物与验证

| 产物 | 路径 | 怎么验证 |
| --- | --- | --- |
| Windows 可执行 | `deliverables/SHIFT_Windows_v0.4/SHIFT.exe` | 双击启动；打包脚本会先跑一次 headless smoke，输出里应有 `"smoke_exit": 0` |
| Web 版 | `deliverables/SHIFT_Web_v0.4/index.html` | 本地起静态服务器打开（直接 file:// 会被 CORS 拦） |
| 角色烘焙库 | `prototype/data/avatar/baked_parts.json` | 回归里的 `asset_library_probe` / `avatar_variety_probe` 会校验条目数 |
| 回归摘要 | `deliverables/regression/regression_summary.md` | 末行 `TOTAL` 的 failures 必须为 0 |
| 验收截图 | `deliverables/screenshots_v0.4/` | 直接看图；合成图在 `deliverables/*.png` |

### 单跑一个探针

```powershell
$g = 'D:\saint_ruin\tools\godot\godot_console.exe'
& $g --headless --path .\prototype --script res://tests/assembly_probe.gd
```

探针约定：成功打印 `XXX PASS | …`，失败打印 `XXX FAIL | …`，
末行 `XXX SUMMARY | passes=N failures=N`。

> **注意**：探针有语法错误时 headless 会挂住不退出。先用
> `--check-only --script res://<file>.gd` 过一遍语法再跑。

### 推送

仓库**不使用 Git LFS**，所有文件都是普通 Git 对象。

```powershell
# 增量同步（推荐日常用）：只同步源码/文档/合成图
powershell -ExecutionPolicy Bypass -File .\tools\sync_to_gitcode.ps1 -Message "feat: ..."

# 需要重建单提交历史时才用（会 force-push，旧历史消失）
powershell -ExecutionPolicy Bypass -File .\tools\push_fresh_history.ps1 -Confirm
```

**不同步的内容**（可再生产物，单个 `SHIFT.exe` 就有 104 MB，超过 GitCode 对普通
Git 的 100 MB 单文件上限，所以既不进 Git 也不进 LFS）：

`deliverables/SHIFT_Windows_v0.4/`、`deliverables/SHIFT_Web_v0.4/`、
`deliverables/screenshots*/`、各个 `*.zip` / `*.rar`。

这些都完整保留在本地，用上面的命令随时重建；清单见
[deliverables/ARTIFACTS.md](deliverables/ARTIFACTS.md)。

---

## 仓库结构

```
shift-pixel/
├── prototype/            Godot 工程（GDScript，唯一玩法主体）
│   ├── sim.gd            模拟核心：排班 → 结算 → 报告 → 终局
│   ├── game_shell.gd     主界面：三页签 + 面板
│   ├── room_graph_*.gd   PCG 生成器 / 验证器（v3.0）
│   ├── graybox_3d_view.gd 灰盒渲染
│   ├── data/             数据（平衡、防御、障碍、名字…）
│   └── tests/            69 个探针
├── deliverables/         构建产物与证据（exe / pck / web / 截图 / 分页文档 / 回归）
├── docs/                 文档唯一入口（见 docs/README.md）
├── maker_project/        TapTap Maker / UrhoX 移植（dev kit + shift_habitat）
├── mht_assets/           已筛选的参考素材
├── research/             Chinese-Jev / psydef 研究
└── tools/                构建、导出、回归、迁移脚本
```

---

## 关键约定

- **数值与几何的唯一权威**是 `prototype/room_graph_generator.gd` + `room_graph_validator.gd`；
  Maker 侧只渲染，不独立改图。
- **契约现行版**：`deliverables/SHIFT_第二阶段PCG图数据契约_v0.3.json`（v0.2 已过期）。
- **单位与坐标**：米；`Y=(floor-1)*3.6`；`rect=[min_x,min_z,width,depth]`；格 0.5 m。
- **不要**再往文件名里堆版本号；同一主题只留一份现行文档，旧版进 `docs/90-archive/`。

---

## 已知边界（完整版见现状文档）

- 主流程 6 人 / 单层；灰盒 8 人 / 双层，两者**尚未合并**。
- 音频为 **0**。
- 涌现引擎、社交记忆、经济-生存-经营、共病、动态响应这 5 个模块**没有被游戏代码引用**。
- `persona_adapter` **从未实例化**，模型通路未启用。
- Maker 侧 `project: unbound`，不能远端构建/提审。
