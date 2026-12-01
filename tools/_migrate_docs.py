import pathlib, shutil, json

root = pathlib.Path(r"D:\shift-pixel")
docs = root / "docs"
for sub in ["00-status", "10-design", "20-phase2", "30-maker", "40-research", "90-archive"]:
    (docs / sub).mkdir(parents=True, exist_ok=True)

mapping = {
    # 根目录
    "SHIFT原型GDD_v0.1.md": "10-design/GDD_v0.1.md",
    "SHIFT工作轮班循环提案.md": "10-design/工作轮班循环提案.md",
    "岗位物资协调与目标族提案.md": "10-design/岗位物资协调与目标族提案.md",
    "核心游戏循环提案_v0.1.md": "10-design/核心游戏循环提案_v0.1.md",
    "玩法切入点对照.md": "10-design/玩法切入点对照.md",
    "福柯参考与游戏设计问题.md": "10-design/福柯参考与游戏设计问题.md",
    "设计决策记录.md": "10-design/设计决策记录.md",
    "聊天转录.md": "90-archive/聊天转录.md",
    "图片素材溯源.md": "40-research/图片素材溯源.md",
    # deliverables
    "deliverables/SHIFT_功能策划_全景监视与居民主体_v0.2.md": "10-design/功能策划_全景监视与居民主体_v0.2.md",
    "deliverables/SHIFT_生存资源与群系规格_v0.1.md": "10-design/生存资源与群系规格_v0.1.md",
    "deliverables/SHIFT_空间骨架与生存资源规格_v1.0.md": "10-design/空间骨架与生存资源规格_v1.0.md",
    "deliverables/SHIFT_空间骨架与生存资源_落地说明_v1.1.md": "10-design/空间骨架与生存资源_落地说明_v1.1.md",
    "deliverables/体素资产与渲染规范_v0.2.md": "10-design/体素资产与渲染规范_v0.2.md",
    "deliverables/SHIFT_防御机制决策链_现状与缺口_v1.0.md": "10-design/防御机制决策链_现状与缺口_v1.0.md",
    "deliverables/SHIFT_防御机制决策链_缺口清单_v2.0.md": "10-design/防御机制决策链_缺口清单_v2.0.md",
    "deliverables/精神障碍与防御_候选清单_v0.1.md": "10-design/精神障碍与防御_候选清单_v0.1.md",
    "deliverables/SHIFT_决策层v2_实施记录.md": "10-design/决策层v2_实施记录.md",
    "deliverables/实机展示与资产确认说明.md": "10-design/实机展示与资产确认说明.md",
    "deliverables/SHIFT_第二阶段灰盒交付说明_v0.2.md": "90-archive/第二阶段灰盒交付说明_v0.2.md",
    "deliverables/SHIFT_第二阶段灰盒验收说明_v0.1.md": "90-archive/第二阶段灰盒验收说明_v0.1.md",
    "deliverables/SHIFT_第二阶段实机验收清单_v0.1.md": "20-phase2/第二阶段实机验收清单_v0.1.md",
    "deliverables/SHIFT_Maker灰盒_验收记录.md": "30-maker/Maker灰盒_验收记录.md",
}

moved, skipped = [], []
for src_rel, dst_rel in mapping.items():
    src = root / src_rel
    dst = docs / dst_rel
    if not src.exists():
        skipped.append((src_rel, "missing"))
        continue
    if dst.exists():
        skipped.append((src_rel, "target exists"))
        continue
    dst.parent.mkdir(parents=True, exist_ok=True)
    shutil.move(str(src), str(dst))
    moved.append((src_rel, dst_rel))

print(json.dumps({"moved": moved, "skipped": skipped}, ensure_ascii=False, indent=1))
