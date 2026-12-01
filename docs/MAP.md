# 路径映射与失效版本清单

> 2026-11-10 的整理：把散落的 Markdown 全部收进 `docs/`。
> 下表左边是**旧路径**（可能在历史提交、旧会话记录、旧压缩包里出现），右边是**现行路径**。

---

## 1. 已移动的文件

| 旧路径 | 新路径 |
| --- | --- |
| `SHIFT原型GDD_v0.1.md` | `docs/10-design/GDD_v0.1.md` |
| `SHIFT工作轮班循环提案.md` | `docs/10-design/工作轮班循环提案.md` |
| `岗位物资协调与目标族提案.md` | `docs/10-design/岗位物资协调与目标族提案.md` |
| `核心游戏循环提案_v0.1.md` | `docs/10-design/核心游戏循环提案_v0.1.md` |
| `玩法切入点对照.md` | `docs/10-design/玩法切入点对照.md` |
| `福柯参考与游戏设计问题.md` | `docs/10-design/福柯参考与游戏设计问题.md` |
| `设计决策记录.md` | `docs/10-design/设计决策记录.md` |
| `聊天转录.md` | `docs/90-archive/聊天转录.md` |
| `图片素材溯源.md` | `docs/40-research/图片素材溯源.md` |
| `deliverables/SHIFT_功能策划_全景监视与居民主体_v0.2.md` | `docs/10-design/功能策划_全景监视与居民主体_v0.2.md` |
| `deliverables/SHIFT_生存资源与群系规格_v0.1.md` | `docs/10-design/生存资源与群系规格_v0.1.md` |
| `deliverables/SHIFT_空间骨架与生存资源规格_v1.0.md` | `docs/10-design/空间骨架与生存资源规格_v1.0.md` |
| `deliverables/SHIFT_空间骨架与生存资源_落地说明_v1.1.md` | `docs/10-design/空间骨架与生存资源_落地说明_v1.1.md` |
| `deliverables/体素资产与渲染规范_v0.2.md` | `docs/10-design/体素资产与渲染规范_v0.2.md` |
| `deliverables/SHIFT_防御机制决策链_现状与缺口_v1.0.md` | `docs/10-design/防御机制决策链_现状与缺口_v1.0.md` |
| `deliverables/SHIFT_防御机制决策链_缺口清单_v2.0.md` | `docs/10-design/防御机制决策链_缺口清单_v2.0.md` |
| `deliverables/精神障碍与防御_候选清单_v0.1.md` | `docs/10-design/精神障碍与防御_候选清单_v0.1.md` |
| `deliverables/SHIFT_决策层v2_实施记录.md` | `docs/10-design/决策层v2_实施记录.md` |
| `deliverables/实机展示与资产确认说明.md` | `docs/10-design/实机展示与资产确认说明.md` |
| `deliverables/SHIFT_第二阶段灰盒交付说明_v0.2.md` | `docs/90-archive/第二阶段灰盒交付说明_v0.2.md` |
| `deliverables/SHIFT_第二阶段灰盒验收说明_v0.1.md` | `docs/90-archive/第二阶段灰盒验收说明_v0.1.md` |
| `deliverables/SHIFT_第二阶段实机验收清单_v0.1.md` | `docs/20-phase2/第二阶段实机验收清单_v0.1.md` |
| `deliverables/SHIFT_Maker灰盒_验收记录.md` | `docs/30-maker/Maker灰盒_验收记录.md` |

## 2. 原地保留（构建产物/证据，勿移动）

| 路径 | 原因 |
| --- | --- |
| `deliverables/design2/*.html` | Web 包会引用，属构建产物 |
| `deliverables/SHIFT_Web_v0.4/`、`SHIFT_Windows_v0.4/` | 交付包 |
| `deliverables/regression/` | 自动生成，随跑批覆盖 |
| `deliverables/screenshots_v0.4/` | 证据图 |
| `deliverables/*.json` | 契约与证据，路径被工具引用 |

## 3. 已失效的版本（不要再引用）

| 文件 | 为什么失效 |
| --- | --- |
| `docs/90-archive/第二阶段灰盒交付说明_v0.2.md` | 写的是 v2.1 生成器、9 条走廊、300 Seed 全过；v3 之后全部不成立 |
| `docs/90-archive/第二阶段灰盒验收说明_v0.1.md` | 同上，且验收项少 |
| `deliverables/SHIFT_第二阶段PCG图数据契约_v0.2.json` | 走廊 `kind_enum` 只有 `ring/spur`，与 v3 产出不符；现行是 `_v0.3.json` |
| `deliverables/SHIFT_目标达成证据_final.json` / `_v1.0` ~ `_v8.0` | 历史快照，统计口径各不相同；现行验收看 `deliverables/regression/` |
| `deliverables/design/`（5 页旧版 HTML） | 已被 `design2/`（14 页）取代 |

## 4. 本轮新增的文档（不在旧路径里）

| 新增 | 作用 |
| --- | --- |
| `docs/20-phase2/世界系统接入说明.md` | 5 个孤儿模块如何接进 `sim.execute()`，含接线坑与实测数字 |
| `docs/30-maker/405排障与登录修复.md` | 405/401 实测矩阵、误判原因、`tools/maker_login.py` 用法 |
| `docs/00-status/现状与保真反馈.md` | 每轮重写，作为唯一"能玩/不能宣称"口径 |

## 5. 仍未收拢、需要你确认的

| 项 | 现状 | 建议 |
| --- | --- | --- |
| `deliverables/*.zip`、`*.rar`（多个 20–40 MB 包） | 与当前源码不同步 | 确认后可删，或归档到外部存储 |
| `deliverables/SHIFT_操作指引_v0.1~v0.4.html` | 四个版本并存 | 只保留 v0.4，其余归档 |
| `tools/` 下约 200 个 `_*.py` 一次性脚本 | 历史补丁脚本 | 已不影响运行；建议移到 `tools/_archive/` |
| `research/chinese-jev`、`research/psydef` | 研究产物 | 保留，但不在主交付链路 |
