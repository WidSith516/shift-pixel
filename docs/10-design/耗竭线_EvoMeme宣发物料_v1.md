# 《耗竭线》EvoMeme 宣发物料 v1

状态：EvoMeme Web 预览已通过；公开发行已提交，等待平台审核。当前产品仍是可玩原型。

## 页面信息

- 标题：耗竭线 / EXHAUSTION LINE
- 副标题：班次会结束，后果仍在继续。
- 类别：Simulator、Management
- 建议标签：管理模拟、交班叙事、资源分配、机构伦理、可重复推演
- 适龄提示：讨论排斥、资源短缺、心理健康档案语言、机构分类、隐私与强制处置后果；不呈现具体暴力过程。

## EvoMeme 简介

你负责一座封闭设施的岗位、供给、门禁与交班记录。居民同时生活、工作并建立关系；资源短缺与制度安排会改变后续班次。决定不只影响当下，也会留下需要核对的记录。

《耗竭线》是一款仍在开发中的管理模拟原型。行动是否合法、人物能否到达、资源如何结算，都由游戏规则决定。Windows 本地双模型体验包可在玩家主动请求时使用 Laya 为规则允许的行动候选排序，并用 Qwen 生成访谈、事件短句与交接草稿；生成文字不是事实证明。EvoMeme Web 试玩版不包含本地模型权重与 sidecar，运行规则与模板回退，不执行本地模型推理。

## 社交短文案

### 中文

班次会结束，后果仍在继续。

在《耗竭线》中管理一座逐渐透支的封闭设施：安排岗位、分配供给、处理门禁，并在交班时核对每条记录。这里的模型建议只会在规则允许的选项间排序；实际行动与结算仍由规则决定。

可玩管理模拟原型。含资源短缺、社会排斥、心理健康档案语言与强制处置后果等主题。

### English

The shift ends. Its consequences do not.

Manage a sealed facility in EXHAUSTION LINE: assign duties, ration supplies, manage access, and review the record at handover. Optional model suggestions rank only rule-legal choices; rules remain authoritative for actions and outcomes.

A playable management-simulation prototype. Themes include scarcity, exclusion, institutional records, privacy, and coercive outcomes.

## 头图与配图

- EvoMeme 封面：`deliverables/EvoMeme_Tripo_TitleArt_20261130/cover_16x9.jpg`，1600×900，约 204 KB。
- 社交方图：`deliverables/EvoMeme_Tripo_TitleArt_20261130/social_square.jpg`，1080×1080，约 154 KB。
- 社交竖图：`deliverables/EvoMeme_Tripo_TitleArt_20261130/social_portrait.jpg`，1080×1350，约 198 KB。
- 游戏主菜单背景：`prototype/art/branding/title_diorama.jpg`，1600×900，约 140 KB；主菜单以独立 UI 呈现标题和操作按钮。
- 3D 源模型：`deliverables/EvoMeme_Tripo_TitleArt_20261130/voxel_institution_diorama.glb`。原始 Tripo 预览与生成记录同目录保存。
- 模型来源：Tripo API v3，P2-20260801；任务 `b200b204-0c3c-455f-8152-3b30fa134ff0`；生成记录标注 110 credits。API 密钥未写入项目或物料。
- 主视觉：封闭设施、屋顶水箱、服务庭院与维护区。视觉以低面数体块和像素化处理统一，输出为平面图；不暗示该模型是游戏内实时设施。

## 30 秒预告剪辑脚本

| 时间 | 画面 | 屏幕文案 / 旁白 |
| --- | --- | --- |
| 0–4 秒 | Tripo 设施头图由暗场显现，停在屋顶水箱和庭院 | 班次会结束。 |
| 4–9 秒 | 主菜单切入剧本选择；快速展示名单与起始供给 | 但供给、岗位和关系不会归零。 |
| 9–15 秒 | 游戏场景、居民安排与资源面板的实机截取 | 你安排下一班，也核对安排留下的后果。 |
| 15–21 秒 | 事件、居民行为和交班记录切换 | 记录有来源，也有边界。 |
| 21–26 秒 | 规则允许的行动建议与回执审计界面 | Windows 本地模型版：建议只排序合法选项，规则负责结算。 |
| 26–30 秒 | 头图和产品名定帧 | 耗竭线 / EXHAUSTION LINE。Web 试玩版不运行本地模型。 |

## AI 与版本说明

- Windows 本地模型版：Laya/ONNX 只在玩家主动请求时，为规则层已允许的居民行动候选排序；Qwen 用于访谈回复、事件短句与交接草稿。模型不能直接修改模拟状态。
- Web 试玩版：浏览器运行规则与模板回退；不上传或包含本地模型权重，不在浏览器推理。受 Godot Web 字体运行时限制，试玩界面固定为英文；Windows 本地双模型版仍保留中英切换与中文界面。
- 所有版本：规则系统控制行动合法性、寻路、资源、存活和结算。生成文本需与来源记录区分。
- 上述说法对应已完成的本地双模型 smoke 与源码审计；EvoMeme Web 实际预览已验证 WASM/PCK 解压、WebGL 2、Tripo 背景、英文菜单与内容/AI说明。未验证平台级远程存档；中文 UI 不在 Web 试玩版范围内。

## 资产权利与发布检查

在公开渠道传播前，应遵守 Tripo 账号适用的计划与服务条款；不要提交 API 密钥或带鉴权参数的临时链接。当前 EvoMeme 公开发行已提交审核，审核通过前不宣称已上架广场。
