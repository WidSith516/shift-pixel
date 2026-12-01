# TapTap Maker（UrhoX）· 本机可调用能力清单

> 盘点时间：2026-11-10（Asia/Shanghai）
> 盘点方式：**实测**，不是照抄文档。每条都给了可复现命令或证据文件。
> 结论先行：**引擎、参考资产、本地运行时、MCP 服务进程都可用；项目绑定与账号鉴权不可用。**
> 也就是说：能读、能跑、能验证；不能远端构建、不能提审、不能生成需要账号的素材。

---

## 0. 一句话结论

| 能力层 | 状态 | 依据 |
| --- | --- | --- |
| Maker MCP 服务（19 个工具） | **可启动、可列工具** | `tools/maker_mcp_probe.mjs` 实测 `tool_count: 19` |
| 只读状态工具 `maker_status_lite` | **可用** | 返回 `version 0.0.40 / env production` |
| 需要项目绑定的代理工具（13 个） | **不可用** | `get_ad_config` 返回 `isError:true`，缺 `.maker-mcp/config.json` |
| Maker CLI（30+ 子命令） | **可执行** | `node <runtime>/dist/maker.js --help` 实测 |
| 本地 UrhoX 运行时 | **可运行** | `UrhoXRuntime.exe` 30,983,680 B，跑出 `SHIFT_READY` |
| AI dev kit 参考资产 | **全部离线可用** | 61 篇引擎文档 / 28 个示例 / 21 个库 / 14 个 skill |
| 远端构建 / 提审 / 二维码 | **阻塞** | `tap_auth: missing`，`project: unbound` |

---

## 1. 环境事实（实测输出）

```
Maker MCP server : taptap-maker 0.0.40
launcher         : self runtime
runtime          : C:\Users\admin\.taptap-maker\mcp-runtime\0.0.40\dist\maker.js
node             : v22.23.2
dev kit version  : 20261106-043546（65,018,430 B，来源 cdn，已缓存）
lua lsp          : ready（C:\Users\admin\.taptap-maker\lua-lsp-venv\Scripts\maker-lua-lsp.exe）
python           : ready（3.12.10）
```

`maker_status_lite` 原始返回（2026-11-10 实测）：

```
- project: unbound
- target_dir: D:\shift-pixel\maker_project
- tap_auth: missing
- pat: found            ← 本地存过一个 PAT，但已不被认可
- git: missing_maker_config
- python: ready
- lua_lsp: ready
```

> **诚实说明**：`pat: found` 不代表能登录。`tap_auth: missing` 才是真正状态。
> 之前记录的“PAT 登录页 405”属于浏览器侧登录态问题，不是参数问题；
> 解决它需要一次**人工完成登录**的浏览器会话，自动化绕不过去。

---

## 2. 可调用的 19 个 MCP 工具

### 2.1 本地/只读（不需绑定项目）

| 工具 | 作用 | 本机现状 |
| --- | --- | --- |
| `maker_status_lite` | 项目与工具链状态 | ✅ 可用 |
| `generate_resource_meta` | 生成资源 `.meta` / UUID | 需项目上下文，未验证 |

### 2.2 需要绑定项目的代理工具（当前全部返回 `isError`）

| 工具 | 作用 |
| --- | --- |
| `maker_build_current_directory` | 远端构建 / Web 预览 / 提交 / 推送 |
| `generate_image` / `batch_generate_images` / `edit_image` | 图像素材生成与编辑 |
| `create_3d_asset` | 3D 资产生成全流程（start/query/continue/后处理） |
| `text_to_music` / `text_to_sound_effect` / `batch_sound_effects` | 音乐 / 音效 |
| `text_to_dialogue` / `audition_voices_for_character` / `confirm_character_voice` | 配音 |
| `create_video_task` / `query_video_task` | 视频 |
| `generate_test_qrcode` / `add_test_whitelist` | 测试二维码 / 白名单 |
| `get_ad_config` | 广告配置（**唯一实测的失败样本**） |
| `get_debug_feedbacks` | 调试反馈 |

失败样本原文（`get_ad_config`）：

```json
{"isError": true, "text": "No bound Maker project was found for this proxy tool call. ...
 required_config: D:\\shift-pixel\\maker_project\\.maker-mcp\\config.json
 next_action: Open the Maker project as the active workspace, or pass target_dir explicitly."}
```

> 这不是参数错，是**缺绑定**。`target_dir` 已经传对了，仍然失败。

### 2.3 计费提醒（重要）

`create_video_task` 按秒计费：`2.0` 模型 200 credits/秒、`2.5` 模型 300/秒、`wan` 480p 42 / 720p 84 / 1080p 168。
超过 1000 credits 必须先向用户报估算并拿到明确确认。
**本会话不会主动调用任何生成类工具。**

---

## 3. 可执行的 CLI 子命令（实测 `--help`）

分四组，按“本项目用不用得上”标注：

| 组 | 命令 | 用途 | 本项目 |
| --- | --- | --- | --- |
| 账号/项目 | `login` `pat set` `init` `apps` `doctor` | 登录、绑定、克隆项目 | ⛔ 阻塞在登录 |
| 远端 | `build` `qrcode` `submit`(经 build) | 远端构建、测试码 | ⛔ 需绑定 |
| 本地预览 | `preview install\|prepare\|start\|run\|status\|refresh\|stop\|logs\|screenshot\|validate\|check` | 本地起窗口、截图、校验 | ⛔ **仍需绑定**（实测见 §3.1） |
| 画布 | `canvas capabilities\|list\|pages\|templates\|ui-archives\|status\|wait` | UI 设计稿还原、切图、模板 | ⚠️ 需绑定 |
| 工具链 | `dev-kit update` `agents update` `mcp install\|verify\|report` `upgrade` `logs watch` | 维护 | ✅ 可用 |
| 其他 | `console open\|serve\|status\|stop` `image compress` `python doctor\|setup\|path` `lua-lsp doctor\|setup` | 控制台/压缩/环境 | ✅ 可用 |

### 3.1 本地预览：**看起来能用，实际被绑定挡住**

`preview status` 实测（2026-11-10）：

```json
{"ok":false,"protocol_version":1,"result":"FAIL",
 "error":"Error: Preview requires a bound Maker project with .maker-mcp/config.json."}
```

所以 `preview start / screenshot / validate` 全部走不通。
**唯一可用的本地验证通道是直接调 `UrhoXRuntime.exe`**（见 §5），它不需要绑定。

等绑定完成后，命令是这三条（先留着，别现在跑）：

```powershell
$mk = "C:\Users\admin\.taptap-maker\mcp-runtime\0.0.40\dist\maker.js"
$proj = "D:\shift-pixel\maker_project\shift_habitat"
node $mk preview start --target-dir $proj --json
node $mk preview screenshot --target-dir $proj --output-dir D:\shift-pixel\deliverables\screenshots_v0.4\maker --json
node $mk preview validate --target-dir $proj --mode validate --entry main.lua --json
```

> 约束（来自 Maker 策略）：`refresh` 会重启窗口并**丢失内存状态**；
> 已停止的会话**不要自动拉起**。截图必须给明确帧号。
> **注意 `--target-dir` 用 `shift_habitat`，不是 `maker_project`**：前者才是含 `main.lua` 的工程根。

### 3.2 环境自检：`doctor` 实测正常

```json
{"auth":{"pat":true,"tap_auth":false},
 "git":{"installed":true,"version":"git version 2.45.2.windows.1"},
 "python":{"ready":true,"version":"3.12.10"},
 "lua_lsp":{"ready":true,"version":"maker-lua-lsp 0.22.2"},
 "dev_kit":{"ready":true,"installedVersion":{"version":"20261106-043546"}},
 "project":{"source":"none"}}
```

这组数字说明：**工具链没问题，缺的只是账号与项目绑定**。

---

## 4. 离线参考资产（可检索、可直接引用）

| 资产 | 数量 | 路径 | 用途 |
| --- | --- | --- | --- |
| 引擎文档 | 61 篇（41 篇 recipes） | `maker_project/engine-docs/` | API、渲染、UI、网络、体素 |
| 示例 | 28 个（17 个单文件 + 11 个工程） | `maker_project/examples/` | 体素世界、TPS、UI 库、视频、角色 |
| 库 | 21 个模块 / 151 文件 | `maker_project/urhox-libs/` | UI、网络、相机、物理、精灵、商店 |
| 脚手架 | 4 个 + README | `maker_project/templates/` | 2D / 2D 物理 / 3D 场景 / 3D 角色 |
| Schema | 4 个 | `maker_project/schemas/` | project / resources / settings / i18n |
| 类型定义 | 281 个 `.d.lua` | `maker_project/.emmylua/` | LSP 补全；`Events.d.lua` 177 个事件 |
| Agent skills | 14 个（项目）+ 6 个（runtime） | `.installer/skills/`、`~/.taptap-maker/skills/` | 材质、UI 风格、FSM、广告、成就、大厅 |
| 运行时文档 | 3 篇（77 KB / 36 KB / 22 KB） | `~/.taptap-maker/mcp-runtime/0.0.40/docs/` | 控制台、本地预览、MCP 排障 |

### 4.1 对本项目最有用的 6 个 skill

| skill | 为什么对 SHIFT 有用 |
| --- | --- |
| `materials` | 35+ 预制 PBR 材质；灰盒要“冷硬工业”需要它 |
| `ui-pixelforge` | 像素/复古/硬边阴影 —— 与体素像素风最接近的一套主题 |
| `ui-astroon` | 深色渐变霓虹 —— 备选（偏科幻） |
| `run-lua-validate` | 改 Lua 后跑运行时校验/截图，等价于 Godot 侧的探针 |
| `setup-ads` | 若走 TapTap 商业化，必须先读它再动广告代码 |
| `custom-lobby` | 若做多人，大厅入口必须按它来 |

---

## 5. 现有 Maker 工程（`maker_project/shift_habitat`）真实状态

| 项 | 值 | 说明 |
| --- | --- | --- |
| `main.lua` | 847 行 | 场景入口：灯光/相机/角色/7 页读板/切片 |
| `scripts/habitat.lua` | 306 行 | 数据加载 + 几何构建 |
| `assets/data/room_graph.json` | 142,526 B | 从 Godot 侧导出，seed 20261108 |
| 生成内容 | 24 房 / 20 主要 / 24 门 / 9 走廊 / 2 楼梯 / 36 家具 / 21 热区 / 8 居民 | 运行日志 `SHIFT_*_OK` |
| 坐标 | 米；`Y=(floor-1)*3.6`；`rect=[min_x,min_z,w,d]` | 与 Godot 契约一致 |
| 已知阻塞 | 缺 `Cube/Day` IBL 与中文字体 → PBR 颜色压成灰阶、中文显示不全 | 截图里“有几何但没颜色” |
| 账号阻塞 | 未绑定项目，`tap_auth: missing` | 远端构建不可用 |

复现：

```powershell
$dir = "D:\shift-pixel\maker_project\shift_habitat"
D:\shift-pixel\maker_project\.cli\UrhoXRuntime.exe "$dir\main.lua" `
  -tapcode_dir=$dir -skip_login -p=Res -log=info -w -width=1415 -height=796 `
  -nosound -screenshot=D:\shift-pixel\deliverables\screenshots_v0.4\maker_site.png -screenshot-frame=180
```

---

## 6. 明确不可用的部分（不要在这些上面浪费时间）

1. **远端构建 / 提审 / 推送**：需 `taptap-maker init` 绑定 + 登录。405 是浏览器登录态问题。
2. **素材生成**（图/视频/音乐/配音/3D）：需绑定项目；视频还要 credits。
3. **画布/设计稿还原**：`canvas` 系列需绑定项目。
4. **广告配置**：`get_ad_config` 需绑定；不绑定就别写广告代码。
5. **中文字体与 IBL**：本机运行时缺资源，属于**运行时分发包**缺件，不是代码错。

---

## 7. 已经真正用进游戏的 Maker 资产

「可调用」不等于「已调用」。下表是**已经在游戏里生效、可复核**的部分：

| 资产 | 用在哪 | 复核方式 |
| --- | --- | --- |
| `FusionPixel-12px-Prop-zh_hans.ttf`（ui-pixelforge） | 游戏主字体 | `prototype/fonts/FusionPixel-zh-hans.ttf` 与 dev-kit 文件 SHA256 一致 |
| `NotoSansSC-Black.ttf`（ui-brawlforge） | 字体回退（缺字时） | 同上，SHA256 一致 |
| PixelForge 间距令牌 `xs4/sm8/md12/lg16/xl24/xxl32` | 主界面外边距、分区间距、卡片间距 | `prototype/data/maker_tokens.json` + `maker_assets_probe` 逐项断言 |
| PixelForge 圆角令牌 `sm2/lg4` | 面板与按钮圆角 | 同上 |
| PixelForge 字号令牌 `display28/headline22/title18/body14` | 主题字号表 | 同上 |
| 语义色角色表（background/surface/border/text/…） | 主题角色定义 | 同上（色值仍用 SHIFT 冷硬工业色板，未照搬霓虹紫） |

抽取脚本：`tools/extract_maker_tokens.py`（会写入源文件路径 + SHA256 + 抽取时间）。
验证探针：`prototype/tests/maker_assets_probe.gd`（31 项，含"内嵌字体真的被装上"与"内衬来自令牌"）。

> 为什么不用 PixelForge 的配色：它是深紫霓虹风，和 SHIFT 的冷硬工业写实向冲突。
> 借用它的**结构令牌**（间距/圆角/字号/角色），配色仍按项目自身色板，这是有意的取舍。

### 7.1 真正跑通的第一个 MCP 工具（不是只读状态）

`generate_resource_meta` 是**本地工具**，不需要绑定项目，只要工程里有合法 `project.json`。
本轮补了 `maker_project/shift_habitat/project.json`（按 `schemas/project.schema.json`），然后：

```powershell
node tools\maker_mcp_probe.mjs generate_resource_meta `
  '{\"target_dir\":\"D:\\\\shift-pixel\\\\maker_project\\\\shift_habitat\",\"paths\":[\"main.lua\",\"scripts/habitat.lua\",\"scripts/selftest.lua\",\"assets/data/room_graph.json\"]}'
```

返回 `success:true`，实际产出 4 个 `.meta`（带 UUID）：

| 文件 | UUID |
| --- | --- |
| `main.lua.meta` | `C-EUyd3j-geJVukocjRp3SK_` |
| `scripts/habitat.lua.meta` | 已生成 |
| `scripts/selftest.lua.meta` | 已生成 |
| `assets/data/room_graph.json.meta` | `F6w60XASrQbpej1QtoAFrGeP` |

这是本轮唯一一次**真正让 Maker 侧工具产出可用文件**的调用（其余生成类工具都要绑定+计费）。
生成后重跑本地运行时，`SHIFT_READY` 与全部数量行不变，说明 `.meta` 没有破坏工程。

### 7.2 补光修复（IBL 缺件的可行替代）

引擎固定向 `Cube/Day/DaySpecularHDR.dds` 取 IBL，而 `Res.pak` 里只有一张
128×8192 的 2D 条纹图（DXGI 61 / TEXTURE2D / arraySize 1），**不是可直接用的 cubemap**，
重建格式属于瞎猜，会静默降级渲染，所以不做。

改为在我们自己的 `main.lua` 里补光（源码保持 ASCII，模板 `tools/gen/main.lua.txt` 同步改）：

- `zone.ambientColor` 0.30 → **0.46**
- fill 光 0.30 → **0.42**
- 新增 4 盏点光：`F1CourtLight` / `F1LaneLight` / `F2RingLight` / `F2PrivLight`

量化结果（同一帧号 180，同样 1415×796）：

| 版本 | 舞台区可辨色数 |
| --- | --- |
| 补光前 | **1010** |
| 补光后 | **1171**（+16%） |

截图：`deliverables/screenshots_v0.4/maker_site_lit.png`。
IBL 报错仍在（引擎级缺件），但画面不再是"整片灰白分不出房间"。

---

## 8. 证据文件

| 证据 | 路径 |
| --- | --- |
| MCP 工具清单 + 状态调用 | 本文件 §2；复跑 `node tools\maker_mcp_probe.mjs` |
| dev kit 安装记录 | `deliverables/maker_devkit.log` |
| MCP 验证记录 | `deliverables/maker_mcp_verify.log` |
| init 记录（停在登录） | `deliverables/maker_init.log` |
| 运行日志 | `deliverables/SHIFT_Maker_运行日志.log` |
| 灰盒验收记录 | `docs/30-maker/Maker灰盒_验收记录.md` |
| 运行时截图 | `deliverables/screenshots_v0.4/maker_site.png` |
