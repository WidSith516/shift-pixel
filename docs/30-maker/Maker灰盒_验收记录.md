# SHIFT · Maker / UrhoX 灰盒 验收记录

记录时间：2026-11-08 18:46（Asia/Shanghai）
工程目录：`D:\shift-pixel\maker_project\shift_habitat`
运行方式：命令行本地 Runtime（不依赖账号与远端构建）

---

## 1. 本次真正落地了什么

| 需求 | 落地位置 | 状态 |
| --- | --- | --- |
| 在 Maker 目标引擎里跑起来 | `shift_habitat/main.lua` + `.cli\UrhoXRuntime.exe` | 已运行，日志 `SHIFT_READY` |
| 多层分层 | 生成器楼层 1/2，`Y=(floor-1)*3.6`，楼梯、楼板、切片切换（0/1/2 键） | 已实现 |
| 室内装潢（家具层） | 36 件家具来自 `obstacles`，桌面/柜体两层实体 + 私室暖色材质 | 已实现（灰盒体块） |
| 空间流送 / 走廊与门 | 9 条走廊（含中环廊路线带）、24 道门在墙上真实开口（含过梁、门槛条） | 已实现 |
| PCG 房间 | 数据来自 Godot 生成器 `seed=20261108`，24 房间 / 20 主要房间 / 4 前厅 / 8 私室 | 已接入 |
| 户内可达性 | 门开口按 `door.wall` 切墙，不再是「整面墙 + 贴片门」 | 已实现 |
| 多页信息密度 | 7 页（现场 / 调度 / 居民 / 分形 / 报告 / 资源 / 教程与来源） | 已实现 |
| 热区 + 行动范式 | 21 个热区体块；分形页列出回避/借道/守候三种范式 | 已实现（体块级） |
| 底部阅读条来源标注 | 教程页列出 seed、schema、数量、单位与「灰盒非最终美术」声明 | 已实现 |
| 居民可见 | 8 名居民体块 + 轻微漂移 | 已实现（碰撞/寻路未做） |

运行时日志关键行：

```
SHIFT_GRAPH_OK seed=20261108 schema=SHIFT-room-graph-v2 rooms=24 major=20 doors=24 corridors=9 stairs=2 obstacles=36
SHIFT_BUILD_OK rooms=24
SHIFT_HOTSPOTS_OK hotspots=21
SHIFT_ACTORS_OK residents=8
SHIFT_READY
```

完整日志：`deliverables/SHIFT_Maker_运行日志.log`

---

## 2. 已知未通过项（必须如实标注）

### 2.1 3D 几何在截图中不可确认（阻塞）

截图为 `deliverables/screenshots_v0.4/maker_site.png`（1415×796，真实引擎捕获，非合成图）。
数值分析结果：

- 舞台区（x 0–1040，y 52–720）共 1726 种颜色，存在斜向结构带与约 10×23 的块状结构，
  说明**有 3D 内容在渲染**；
- 但**没有出现任何暖色（相对色偏 > 50）像素**，即门条、热区、居民标记色全部缺失；
- 一个最小探针场景（明暗光照 + 单盒体）在同一运行时下也只剩轮廓线，结论：**该运行时缺少
  `Cube/Day` 环境贴图/IBL 资源，PBR 漫反射被压成一档灰度**，颜色差异丢失。

因此：`two_floors / rooms_distinct / doors_visible / furniture / residents` 五项
**在本机截图上仍为 UNDETERMINED 或 FAIL**，不能宣称已通过视觉验收。

### 2.2 账号链路（405）

- Maker MCP 已安装并验证通过：`mcp verify → ok:true`，19 个工具，`mode:self`。
- `init` 卡在 PAT 登录，页面 `https://maker.taptap.cn/pat-tokens?code=…` 返回 **405**。
- 参数层面核对结果（已逐项实测，服务端均正常，问题在浏览器端状态，不在参数）：

| 探测 | 结果 |
| --- | --- |
| `GET /pat-tokens?code=…` | 200，返回 11 KB 前端页面 |
| `GET /api/v1/user/pat-tokens` | 401 `AUTH_TOKEN_MISSING`（符合预期，缺登录态） |
| `POST /api/v1/user/pat-tokens {name,code}` | 401 `AUTH_TOKEN_MISSING` |
| `OPTIONS` 预检 | 204，允许 `authorization,content-type` |
| `GET /login` | 200 |
| `GET /api/v1/cli-auth/result?code=` | 200 `{}`（CLI 轮询端点正常） |
| code 格式要求 | 16–128 位 `[A-Za-z0-9_-]`，CLI 生成 32 位 base64url，格式合法 |

结论：CLI 参数无误；405 来自浏览器在页面内未取得登录态（跨域/代理/缓存/登录未完成）后
发起请求。需要的是一次**人工完成登录**的浏览器会话。

---

## 3. 复现命令

```powershell
# 1) 重新导出房间图（Godot 侧）
python tools\export_graph.py 20261108

# 2) 生成 ASCII 安全的 Lua 源码（不要在编辑器里直接存 UTF-8 中文）
cd tools\gen; node build_sources.js

# 3) 本地运行 + 截图
$dir = "D:\shift-pixel\maker_project\shift_habitat"
D:\shift-pixel\maker_project\.cli\UrhoXRuntime.exe "$dir\main.lua" `
  -tapcode_dir=$dir -skip_login -p=Res -log=info -w -width=1415 -height=796 `
  -nosound -screenshot=D:\shift-pixel\deliverables\screenshots_v0.4\maker_site.png -screenshot-frame=180
```

Godot 侧独立校验仍为：`ROOM_GRAPH SUMMARY | passes=93 failures=0`。

---

## 4. 下一步（按优先级）

1. 补 `Cube/Day/*.dds` IBL 与 `fonts/NotoSansSC`，让 PBR 颜色与中文文字在运行时正确显示；
   完成后再做一次截图验收，把 2.1 里的五项判为 PASS/FAIL。
2. 浏览器侧完成一次 Maker 登录（PAT 页面内点「创建 token」），再跑
   `npx -y @taptap/maker init --target-dir D:\shift-pixel\maker_project --pat <token>`
   把本工程绑定为正式 Maker 项目，启用 `taptap-maker preview` 与远端构建。
3. 居民寻路接 `room_graph` 的格子图（0.5 m 网格已在数据里），实现真正的房间间移动。