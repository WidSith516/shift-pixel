# 《耗竭线》AI 决策与发布记录 v0.1

日期：2026-11-30

## 实际 AI 链路

### 1. Laya / ONNX：合法候选排序器

- `prototype/edge_ai_bridge.gd` 先过滤规则层 `legal=true` 候选；模型不能增加候选、改写资源、改变门禁或绕过路径。
- `prototype/inference_client.gd::score_candidates()` 通过 `tools/onnx_sidecar.py` 调用 `models/laya.dyn.int8.onnx`；返回 index/logits/token 数。
- `game_shell.gd` 只在规划期“端侧建议”入口主动请求；请求记录 seed、turn、environment_revision、board 和可观察状态。
- 返回前会复核 seed、班次、环境版本、完整安排和当前可观察状态；过期/非法结果丢弃。通过后写入 native_decisions 审计并进入 ecology actor action。
- 模型不可用时 `edge_ai_bridge.gd` 对同一合法候选集按规则分数回退；回退不冒充模型结果。

### 2. Qwen：文本生成器

- `prototype/inference_client.gd::generate_params()` 通过 `tools/chat_sidecar.py` 调用 `models_chat/qwen2.5-1.5b-instruct-q4_k_m.gguf`。
- 正式访谈由 `talk_window.gd` 使用；事件短句由 `world_event_gen.gd` 生成并保留来源/限制；段末交接草稿由 `game_shell.gd` 以本段登记事实、输出和 delta 为输入。
- 文本不能改变模拟状态，也不能替代来源。失败时保留模板/规则结果；草稿必须核对原始回执。

### 3. 规则系统仍是权威

- 居民合法性、行为候选、路径、设施、资源转换、实际配送、生存和终局仍由 `sim.gd`、`ecology_runtime.gd`、`survival_layer.gd`、`resource_system.gd` 决定。
- 游戏不是“每名 NPC 都由 AI 自由生成”：AI 只在明确入口参与候选排序或文本表达。

## 本次打包

- 最新结构化 PCK：`deliverables/耗竭线_Windows_v0.2/耗竭线.pck`
- 最新包 smoke：`ACCEPT_V3_JSON` 41 项，0 失败；修复后的 smoke 覆盖现场、移动、事件、图谱来源、报告、存档、九段和终局。
- 完整本地 AI 体验包：`deliverables/ExhaustionLine_20261130_AI_final.zip`
- 包含：Windows EXE/PCK、ONNX、Qwen GGUF、tokenizer、Python/ONNX Runtime、两个 sidecar、licenses、中文体验说明。
- 最终 ZIP SHA-256：`C5D23B55522A473F32D3F710E49F5DAE1AF4FBD33D0B43D82D9E82E1700B8C88`
- ONNX smoke：实际返回 4 候选 logits/index/token 数。
- Qwen smoke：实际返回 `ok=true` 文本，模型 `qwen2.5-1.5b-instruct-q4_k_m.gguf`。
- Windows 双模型 smoke：Laya 实际建议进入 actor、Qwen 对话/事件/交接草稿、存读档审计：0 failures。

## EvoMeme CLI 集成

- CLI：`evomeme@0.2.10`；初始化和项目绑定已完成，项目 ID：`b2e61d13-dc39-312f-87a1-4640e1590086`。
- 原始源码历史版本：`64ff86f4-4764-3eae-a50b-25146abd5fab`。此前它不含 Web build，预览曾返回 `BUILD_NOT_FOUND`；此状态已被本次带 `dist/index.html` 的版本取代。
- Web 导出器：官方 Godot 4.7.2 stable standard（非 Mono）；项目无 C# 脚本。
- EvoMeme 单文件上限：33,554,432 bytes。WASM 原始 39,514,754 bytes，gzip payload 10,054,758 bytes；PCK 原始 32,821,104 bytes，gzip payload 29,651,091 bytes；均通过单文件限制。
- gzip 资源使用 `.payload` 文件名，由相对路径浏览器 fetch adapter 解压，避免 CDN 对 `.gz` 扩展名自动设置 `Content-Encoding`。
- 最终上传 manifest：12 个文件，40,052,168 bytes；无超限文件，文本源扫描无 API key/私钥命中。为避免平台大批次超时，公开可玩版本包含 `dist/` 和根说明；完整源码归档作为本地交付物保留，原云端源码历史版本 `64ff...` 仍可访问。
- 已确认 Web build 版本：`feab59d9-c284-3524-92c8-aeb11b689057`。
- EvoMeme 临时预览已成功创建，路由指向 `workspace/dist/index.html`；Edge 实际加载页面、wasm、pck payload 和音频 worklet，WebGL 2 正常，无 Godot/JS 异常。预览截图：`deliverables/log_phase2/evomeme_cloud_preview.png`。
- Web 字体在 Godot Web 下无法使用系统 CJK fallback，即使嵌入 Noto 字体也会显示码位缺字框。因此 Web 预览固定为英文 UI，语言按钮禁用；Windows 本地包仍提供中英切换和中文。内容/AI 边界说明明确 Web 仅用规则与模板、不含本地模型。
- Tripo API v3 使用 P2-20260801 生成体素机构场景；任务 ID `b200b204-0c3c-455f-8152-3b30fa134ff0`，记录 110 credits。GLB、渲染预览、16:9 封面、方形图、竖图和主菜单背景都已生成。
- 宣发图及说明：`deliverables/EvoMeme_Tripo_TitleArt_20261130/`；压缩素材包：`deliverables/耗竭线_EvoMeme_宣发素材包.zip`。主菜单背景实际接入游戏，主菜单探针 11 项通过，语言回归 17 项通过。
- 公开发布请求已提交：publish ID `pwb01a22c1c950071728e4c8163de60cf70`，版本 `feab59d9-c284-3524-92c8-aeb11b689057`，类别 `Simulator` / `Management`，公开可见性。平台文案为“发表成功，审核通过后可在广场查看”。
- 首次随发布上传封面未确认；随后 `evomeme project cover` 单独补传成功，Tripo 头图转换后 WebP 为 58,112 bytes，project cover URL 已返回。当前 publish receipt 的 `errorCode=null`。
- 当前审核状态：`status=PUBLISHING`、`moderationStatus=PENDING`；审核完成前不宣称已出现在公开广场或已有正式 playUrl。临时预览链接：`https://play.evomeme.space/v1/pv_m3otnCKCiBcvdkbnlbc7cc1u/b2e61d13-dc39-312f-87a1-4640e1590086/versions/feab59d9-c284-3524-92c8-aeb11b689057/workspace/dist/index.html`，可能过期。
- 项目页：`https://www.evomeme.com/create/b2e61d13-dc39-312f-87a1-4640e1590086`。
- 曾出现两次 `OPERATION_DEADLINE_EXCEEDED` 和一次 `PUSH_RESULT_UNCONFIRMED`；这些操作没有改变云端版本。最终将发行上传缩减至 12 个对象、40,052,168 bytes，保存版本 `feab...` 后预览通过并提交公开审核。
