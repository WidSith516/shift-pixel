# Maker 绑定与远端构建（已打通）

> 时间：2026-11-10
> 结果：**已绑定 + 远端构建成功 + 测试二维码已生成**。
> 这是项目第一次真正跑通 TapTap Maker 的完整发布链路。

---

## 1. 一句话结论

| 环节 | 之前 | 现在 |
| --- | --- | --- |
| PAT 鉴权 | `pat: found` 但 `tap_auth: missing` | ✅ `tap_auth: found` |
| 项目绑定 | `project: unbound` | ✅ `project: bound` |
| 远端构建 | ⛔ 从未成功 | ✅ **成功，44 秒，17 个进度事件** |
| 测试二维码 | ⛔ 从未生成 | ✅ App ID 1044434 / Developer ID 476357 |
| 预览刷新 | — | ✅ HTTP 200 |

**Maker 项目地址**：<https://maker.taptap.cn/app/551d53fe-b121-4fa8-aa24-9be148798bb1?localDev=1>

---

## 2. 405 的最终答案

之前记的「405 卡住登录」是误判。用你给的 token 实测：

```
GET  /api/v1/user/pat-tokens  (Bearer <PAT>)  -> 401   ← PAT 不能当会话令牌用
CLI: taptap-maker apps --pat <PAT>             -> 成功，返回项目列表
```

也就是说：

- **PAT 不是用来调 `/api/v1/user/pat-tokens` 的**，那个端点要的是浏览器登录态的 access token。
- PAT 的作用是让 **CLI / MCP** 换取 TapTap 身份（`tap-auth.json`），这一步在 `pat set --pat-stdin` 时就完成了。
- 405 只出现在「用非 GET 方法打页面路由」时，是页面路由的正确语义，与登录无关。

所以正确的动作不是"在浏览器里绕过 405"，而是：**把 token 交给 CLI**。

```powershell
node <maker.js> pat set --pat-stdin    # 粘贴 token
```

返回：

```json
{"step":"pat","status":"ok","message":"Maker PAT and TapTap token saved",
 "data":{"pat_path":"...pat.json","tap_auth_path":"...tap-auth.json","kid":"1/EbgJ...9pBw"}}
```

`tap-auth.json` 一出现，`tap_auth` 就从 `missing` 变成 `found`。

---

## 3. 绑定过程与四个真实坑

### 坑 1：`project.json` 不在根目录，在 `.project/`

`maker_status_lite` 报 `project_initialization: missing_project_json`，
检查器期望的路径是 **`.project/project.json`**，放根目录还会被报 `misplaced_config`。

### 坑 2：`version` 不能用模板占位符

`"version": "0.4.{x}"` 被判无效（`version 不能为空或使用模板占位符`），改成 `0.4.0`。

### 坑 3：`settings.json` 的八个必需字段

第一次构建被挡在 `invalid_project_settings`，逐条要求如下（全部满足后才放行）：

| 字段 | 要求值 |
| --- | --- |
| `$schema` | `"../schemas/settings.schema.json"` |
| `sources.engine.tag` | `"stable"` |
| `sources.engine-res.tag` | `"stable"` |
| `sources.official-res.tag` | `"stable"` |
| `build.generate_fs_path` | `true` |
| `build.output_dir` | `"../dist"` |
| `build.asset_dirs` | 只能 `["../assets", "../scripts"]` |
| `build.asset_ignores` | 必须存在（可为空数组） |

### 坑 4：远端入口必须在 `scripts/` 下

构建第一次真的跑起来后，服务端报：

```
入口文件不存在: .../workspace/scripts/main.lua
```

也就是 `project.json` 的 `entry` 会被解析进 `scripts/`。
解决：生成 `scripts/main.lua`，并把 `require("scripts.habitat")` 改成 `require("habitat")`，
`entry` 设为 `"scripts/main.lua"`。根目录 `main.lua` 保留给本地 `UrhoXRuntime.exe` 调试用。

> 现在 `tools/gen/build_sources.js` 会同时生成根 `main.lua` 与 `scripts/main.lua`，
> 两份都写进 `shift_habitat`（本地）和 `shift_bound`（远端绑定），避免两边分叉。

---

## 4. 产物

| 产物 | 值 |
| --- | --- |
| Maker 项目 | `shift-pixel` / `551d53fe-b121-4fa8-aa24-9be148798bb1` |
| 提交 | `2e6d01a` → 分支 `main`（`code_submit_status: succeeded`） |
| 进度 | 17 个事件，100%「构建流程全部完成」 |
| 耗时 | 43.7 s |
| 预览 | `preview_refresh_status: 200` |
| 测试二维码 | `https://tapcode-sce.spark.xd.com/qrcode/m_6sgj_1794312480747.png` |
| App ID / Developer ID | `1044434` / `476357` |

二维码有效期有限，失效后重跑：

```powershell
node tools\maker_mcp_probe.mjs generate_test_qrcode '{"target_dir":"D:\\shift-pixel\\maker_project\\shift_bound"}'
```

---

## 5. 复现步骤（从零到构建）

```powershell
$mk = "C:\Users\admin\.taptap-maker\mcp-runtime\0.0.40\dist\maker.js"

# 1) 存 PAT（token 走 stdin，不进命令历史）
node $mk pat set --pat-stdin

# 2) 确认身份
node $mk apps --json

# 3) 绑定（目标是空目录或已有工程目录）
node $mk init --target-dir D:\shift-pixel\maker_project\shift_bound `
  --app-id 551d53fe-b121-4fa8-aa24-9be148798bb1 --skip-confirm --skip-mcp-install --json

# 4) 写入 .project/{project,resources,settings}.json（见上文四个坑）
# 5) 生成 Lua 源（会同时写 shift_habitat 与 shift_bound）
cd D:\shift-pixel\tools\gen; node build_sources.js; cd D:\shift-pixel

# 6) 远端构建
node tools\maker_mcp_probe.mjs maker_build_current_directory '{"target_dir":"D:\\shift-pixel\\maker_project\\shift_bound"}'

# 7) 测试二维码
node tools\maker_mcp_probe.mjs generate_test_qrcode '{"target_dir":"D:\\shift-pixel\\maker_project\\shift_bound"}'
```

---

## 6. 仍然存在 / 未验证的

1. **远端运行时报错未验证**：`logs watch` 拉到 0 条，因为还没人在设备上真正启动过这局。
   第一次扫码试玩后，日志会落盘到
   `maker_project/shift_bound/.maker/logs/runtime/runtime.log`。
2. **IBL 缺件仍在**：远端构建能过，但 `Cube/Day/DaySpecularHDR.dds` 缺失是运行时资源问题，
   build 阶段不报。实机画面仍可能偏灰白。
3. **中文显示**：本地运行时靠往 `Res/Fonts/` 塞 NotoSansSC 别名解决；
   远端构建用的是 CDN 资源，字体是否齐需要实机截图确认。
4. **`taptap_publish.app_id/developer_id` 目前为空**：二维码走的是测试通道，
   正式提审前需要走 `generate_test_qrcode` 写回或后台绑定。