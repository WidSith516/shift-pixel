# SHIFT 文档中心

> **唯一入口。** 以前文档散在根目录、`deliverables/`、`maker_project/` 三处、共 9 类版本号，
> 现在统一收在 `docs/`。旧的路径映射见 [MAP.md](MAP.md)。

---

## 先看哪一份

| 你想知道 | 看这份 |
| --- | --- |
| 实际 AI 决策链、双模型包、EvoMeme CLI 同步与发布边界 | [10-design/耗竭线_AI决策与发布记录_v0.1.md](10-design/耗竭线_AI决策与发布记录_v0.1.md) |
| EvoMeme 页面简介、内容提示、AI版本边界、头图和预告脚本 | [10-design/耗竭线_EvoMeme宣发物料_v1.md](10-design/耗竭线_EvoMeme宣发物料_v1.md) |
| 居民优先 UX、3D 操作轮盘、头像与可重进截图/视频引导 | [10-design/耗竭线_个体优先UX与角色操作轮盘_v0.1.md](10-design/耗竭线_个体优先UX与角色操作轮盘_v0.1.md) |
| 当前正式标题、语气、术语与游戏内文案迭代 | [10-design/耗竭线文案与包装迭代记录_v0.1.md](10-design/耗竭线文案与包装迭代记录_v0.1.md) |
| 命名与包装方案及已确认决策 | [10-design/命名与包装系统_v2.2.md](10-design/命名与包装系统_v2.2.md) |
| **逐屏批注 / 对齐改动** | [00-status/页面原型对齐讨论稿.md](00-status/页面原型对齐讨论稿.md) · 待确认清单 [待确认问题清单.json](00-status/待确认问题清单.json) |
| 一次性截图评审页（单文件，可直接转发） | `deliverables/页面原型评审.html` |
| 5 个孤儿模块怎么接进主循环的 | [20-phase2/世界系统接入说明.md](20-phase2/世界系统接入说明.md) |
| 角色体素管线怎么做的、到什么程度 | [20-phase2/角色体素管线.md](20-phase2/角色体素管线.md) |
| 角色三档粒度 / 简化面部 / 身体状况 / 实机引导 | [20-phase2/角色细化与实机引导.md](20-phase2/角色细化与实机引导.md) |
| 体型重做（截面轮廓）/ 骨骼动作 / 数据栏与交互 | [20-phase2/体型骨骼与数据栏.md](20-phase2/体型骨骼与数据栏.md) |
| 体素渲染修复（实例缩放）/ 分形 shader 规则 | [20-phase2/体素渲染修复与分形规则.md](20-phase2/体素渲染修复与分形规则.md) |
| 精神核分形（四核 / 流光 / 生长 / 三段橘色） | [20-phase2/精神核分形.md](20-phase2/精神核分形.md) |
| 体素图谱（链路 / 三层叠加 / 按参考图维度染色） | [20-phase2/体素图谱与参考图维度.md](20-phase2/体素图谱与参考图维度.md) |
| 图谱由规则生成（R1–R9 / 内容→维度） | [20-phase2/图谱规则生成.md](20-phase2/图谱规则生成.md) |
| 真三维图谱（Camera3D+MultiMesh）/ 候选方案 / 侧写流程 | [20-phase2/真三维图谱与侧写流程.md](20-phase2/真三维图谱与侧写流程.md) |
| 根系图谱（向下生长 / 权重=主根粗细 / 固定视角） | [20-phase2/根系图谱与决策可视化.md](20-phase2/根系图谱与决策可视化.md) |
| **分层图谱（防御驱使→情绪生成 / 三层红绿边 / 分形链接 / 决策接入）** | [20-phase2/分层图谱：防御驱动与情感生成.md](20-phase2/分层图谱：防御驱动与情感生成.md) |
| 第二阶段灰盒交付了什么、验收数字 | [20-phase2/灰盒交付说明.md](20-phase2/灰盒交付说明.md) |
| 405 到底是什么问题、怎么修 | [30-maker/405排障与登录修复.md](30-maker/405排障与登录修复.md) |
| Maker 绑定与远端构建怎么打通的 | [30-maker/Maker绑定与远端构建.md](30-maker/Maker绑定与远端构建.md) |
| TapTap Maker 有哪些能力可调用、怎么调 | [30-maker/Maker可调用能力清单.md](30-maker/Maker可调用能力清单.md) |
| 给 Maker 侧/给自己的提示词与对齐契约 | [30-maker/调用方式与对齐契约.md](30-maker/调用方式与对齐契约.md) |
| 游戏设计（系统、循环、防御、经济、音画） | `deliverables/design2/index.html`（分页 HTML，14 页） |
| 回归跑批结果 | `deliverables/regression/regression_summary.md` |

---

## 目录

```
docs/
├── README.md                     ← 本文件
├── MAP.md                        ← 旧路径 → 新路径，含"已失效版本"清单
├── 00-status/
│   ├── 现状与保真反馈.md           ← 必读：能玩/不能宣称
│   ├── 页面原型对齐讨论稿.md        ← 逐屏截图 + 问题 + 改法 + 待确认
│   └── 待确认问题清单.json          ← 机器可读：已决 / 未决（含默认值）
├── 10-design/                    ← 策划与规格（Markdown 源）
├── 20-phase2/
│   ├── 灰盒交付说明.md             ← 现行（v3 数字）
│   ├── 世界系统接入说明.md          ← 涌现/社交/经济/共病/动态响应
│   ├── 角色体素管线.md              ← 细粒度体素角色（MultiMesh）
│   └── 第二阶段实机验收清单_v0.1.md
├── 30-maker/
│   ├── Maker可调用能力清单.md
│   ├── 调用方式与对齐契约.md
│   ├── 405排障与登录修复.md
│   ├── Maker绑定与远端构建.md      ← 已打通：绑定/构建/二维码
│   └── Maker灰盒_验收记录.md
├── 40-research/
│   └── 图片素材溯源.md
└── 90-archive/                    ← 归档：保留原貌，不再维护
```

---

## 版本规则（从 2026-11-10 起）

1. **不再用文件名堆版本号**。同一主题只保留一份现行文档，改动写进文末「修订记录」。
2. 被替换的版本进 `90-archive/`，并在 [MAP.md](MAP.md) 里写明"为什么失效"。
3. 数字必须带**可复现命令**或**证据文件路径**；没有证据的数字不进文档。
4. 代码与文档同一次提交：改了生成器/契约，必须同步改本文档与 `deliverables/regression/`。

---

## 文档之外还有哪些交付物

| 类型 | 位置 | 说明 |
| --- | --- | --- |
| 分页设计文档 | `deliverables/design2/` | 14 页 HTML，带可收起边栏 |
| 操作指引 | `deliverables/SHIFT_操作指引_v0.4.html` | 玩家向 |
| 体素资产图鉴 | `deliverables/SHIFT_体素资产图鉴.html` | 76 张 |
| 契约 JSON | `deliverables/SHIFT_第二阶段PCG图数据契约_v0.3.json` | 现行；v0.2 已过期 |
| Maker 令牌 | `prototype/data/maker_tokens.json` | 从 Maker dev-kit 抽取，带 SHA256 |
| 回归报告 | `deliverables/regression/` | 自动生成，唯一验收口径 |
| 证据图 | `deliverables/screenshots_v0.4/tabs/` | 四页各一张 + manifest.json |
| 405 诊断 | `deliverables/maker_auth_diagnose.json` | 实测状态矩阵 |