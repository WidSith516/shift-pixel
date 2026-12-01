from __future__ import annotations

import csv
import io
import os
import tempfile
import zipfile
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BASELINE = ROOT / "deliverables" / "ExhaustionLine_source_20261130_final.bundle"
ENTRY = "ExhaustionLine/prototype/data/localization/ui.csv"
OUTPUT = ROOT / "prototype" / "data" / "localization" / "ui.csv"

# Ordered to match CAMPAIGN_STEPS in tutorial_flow.gd.
STEPS = [
    ("先选一位居民", "从在场名单选择一位居民，观察此刻的行动。", "Select a resident", "Select a resident from the roster and observe their current action."),
    ("查看居民记录", "打开居民检查器，查看能力、疲劳、需求和边界。", "Inspect the resident", "Open the resident inspector and review abilities, fatigue, needs, and boundaries."),
    ("提出一项安排", "为选中的居民更改主要任务。安排是提议，居民可能拒绝。", "Propose an assignment", "Change the selected resident's main task. An assignment is a proposal and may be refused."),
    ("核对物资", "打开资源压力，再进入物资账，查看登记量和可用量。", "Check supplies", "Open Supply Pressure, then the inventory ledger, and compare registered and available stock."),
    ("打开工具箱", "打开左侧工具箱，找到设施与门禁管理。", "Open the toolbox", "Open the toolbox on the left and locate facility and access management."),
    ("查看设施管理", "在工具箱中打开设施管理，了解门禁对通行的影响。", "Inspect facility management", "Open facility management from the toolbox and review how access affects routes."),
    ("选择领取窗口", "领取窗口初始为统一窗口。它会让避开拥挤的居民无法领取；比较后请选择错峰，再开始第一段。", "Choose a collection window", "The window starts as shared. Residents avoiding crowds may miss it; compare the options, choose staggered, then run the first segment."),
    ("执行第一段", "开始本段，观察居民的行动、等待与结果。", "Run the first segment", "Start the segment and observe residents' actions, waiting, and outcomes."),
    ("查看第一段报告", "选择一条报告，比较安排和实际发生的事。", "Review the first report", "Select a report and compare the plan with what actually happened."),
    ("查看冲突记录", "选择教学冲突事件，阅读双方、来源和记录边界。", "Inspect the dispute", "Select the training dispute and review who is involved, its source, and the limits of the record."),
    ("回应冲突", "选择一种回应，留意预期效果和代价。", "Respond to the dispute", "Choose a response and consider its expected effects and costs."),
    ("交接到下一段", "查看本段结果，进入下一段继续安排。", "Advance to the next segment", "Review the results and advance to the next segment."),
    ("打开调度", "打开调度，准备自主安排下一段工作。", "Open dispatch", "Open dispatch to make your own plan for the next segment."),
    ("自主调整安排", "至少修改两位居民的任务，再确认安排。", "Make an open plan", "Change the tasks of at least two residents, then confirm your plan."),
    ("执行第二段", "开始本段，观察自主安排的结果。", "Run the second segment", "Start the segment and observe the results of your plan."),
    ("复核第二段报告", "选择一条报告，比较安排、结果和未知之处。", "Review the second report", "Select a report and compare the plan, result, and remaining unknowns."),
    ("交接到最后一段", "读完报告后进入下一段；物资、疲劳和关系会延续。", "Advance to the final segment", "After reviewing the report, advance; supplies, fatigue, and relationships carry forward."),
    ("再次打开调度", "打开调度，结合新的居民与资源状态准备安排。", "Reopen dispatch", "Open dispatch and plan with the updated resident and resource conditions in mind."),
    ("完成最后的自主安排", "再次调整至少两位居民的任务，然后确认。", "Make the final open plan", "Change tasks for at least two residents again, then confirm."),
    ("执行第三段", "开始最后一段，观察安排与居民实际行动之间的差异。", "Run the third segment", "Start the final segment and compare assignments with residents' actual actions."),
    ("核对材料来源", "打开报告，选择一条材料并核对来源与限制。", "Verify a source", "Open reports, select a record, and verify its source and limits."),
    ("完成教学交接", "读完复盘后确认完成，进入正式剧本选择与居民配置。", "Complete the tutorial", "Confirm after reviewing the report to enter normal scenario and resident selection."),
]

EXTRA = {
    "ui.inventory.preview_note": ("资源卡只做预读，不替代物资账。结算仍以实际库存和生存规则为准。", "This card previews supplies; settlement follows actual stock and survival rules."),
    "tutorial.campaign.resource_compare": ("登记 饭%d / 水%d · 可用 饭%d / 水%d\n预计安全线 饭%d段 / 水%d段", "Registered Food%d/Water%d · Available Food%d/Water%d\nRunway Food%d/Water%d shifts"),
    "tutorial.inventory.confirm": ("已核对物资，继续 →", "Supplies reviewed, continue →"),
    "tutorial.entry.read_brief": ("读完简报，继续选择居民 →", "Read the briefing and choose residents →"),
    "tutorial.roster.select": ("选择一位居民，并阅读右侧的能力、观察、需要与压力边界。读完后再确认名单。", "Select a resident and read their abilities, observations, needs, and stress boundaries before confirming."),
    "tutorial.roster.read": ("已选择居民。请读完右侧能力、观察、需要与压力边界，再确认名单。", "Resident selected. Read their abilities, observations, needs, and stress boundaries before confirming."),
    "tutorial.roster.confirm": ("确认教学名单，进楼 →", "Confirm tutorial roster →"),
    "tutorial.close": ("关闭引导", "Close tutorial"),
    "tutorial.mandatory_hint": ("教学必须完成。退出后重新选择教学，将从头开始。", "Complete the tutorial before continuing. Choose Tutorial again after exiting to restart from the beginning."),
    "tutorial.action_blocked": ("先完成当前教学步骤，再进行其他安排。", "Complete the current tutorial step before making another change."),
    "tutorial.confirm_plan": ("完成开放安排 →", "Confirm open plan →"),
    "tutorial.finish": ("完成教学，进入正式开局 →", "Finish tutorial and begin a normal run →"),
    "tutorial.no_save": ("教学档不写入正式存档；退出后重新选择教学将从头开始。", "Tutorial runs do not use the normal save slot. Choose Tutorial again to restart."),
    "tutorial.no_load": ("教学档不读取正式存档；退出后重新选择教学将从头开始。", "Tutorial runs do not load normal saves. Choose Tutorial again to restart."),
    "tutorial.rollback.failure": ("教学保护：%s。已恢复本段开始前的安排，请调整后重试。", "Tutorial safeguard: %s. The plan before this segment has been restored; adjust it and retry."),
    "tutorial.rollback.failed": ("保护点无法重建，教学状态未改动。", "The checkpoint could not be rebuilt; tutorial state was not changed."),
    "tutorial.rollback.restored": ("已回到教学保护点。", "Returned to the tutorial checkpoint."),
    "tutorial.rollback.death": ("出现了死亡结果", "a death occurred"),
    "tutorial.rollback.shortage": ("本段出现未满足供给", "unmet supply needs occurred this segment"),
    "tutorial.rollback.sickness": ("病弱人数增加", "the number of sick residents increased"),
    "tutorial.conflict.label": ("门厅交接争执", "Handover dispute in the vestibule"),
    "tutorial.conflict.situation": ("两名居民对取水顺序和本段安排发生争执。这是一份现场记录，不是他们全部的经历。", "Two residents dispute the water queue and assignments. This field record is not the whole of their experience."),
    "tutorial.conflict.cause": ("领取窗口和岗位安排使两人在门厅相遇；记录只覆盖当时可见的条件。", "Collection timing and assignments brought the residents together; the record covers only conditions visible at the time."),
    "tutorial.conflict.decision": ("选择一种回应并阅读效果与代价；处理记录不会自动修复设施或补充物资。", "Choose a response and read its effects and costs; resolving a record does not repair facilities or add supplies."),
    "tutorial.conflict.source": ("教学事件：门厅值班记录", "Training event: vestibule duty log"),
    "tutorial.conflict.limit": ("这条记录不包含此前全部对话，也不能确定两人的动机。", "The record does not include every earlier conversation or establish either person's motives."),
    "tutorial.rollback.coercion": ("出现了强制处置", "coercive action occurred"),
    "tutorial.rollback.privacy": ("发生了未授权的信息扩散", "information was shared without authorization"),
    "tutorial.rollback.no_report": ("本段没有生成交接报告", "no handover report was recorded this segment"),
    "tutorial.facilities.locked": ("限制中", "restricted"),
    "tutorial.facilities.open": ("开放", "open"),
    "tutorial.facilities.reviewed": ("已查看 %s：门禁%s。门禁影响通路，不代表在场者的意愿。", "Reviewed %s: access is %s. Access changes routes, not residents' wishes."),
    "tutorial.facilities.confirm": ("已查看门禁，继续 →", "Access reviewed, continue →"),
    "tutorial.facilities.select_room": ("先选择一个房间查看门禁状态。", "Select a room to inspect its access state first."),
    "tutorial.resident.open_inspector": ("打开居民检查器", "Open Resident Inspector"),
    "tutorial.route.safe_required": ("统一窗口会让部分居民无法领取。请选择错峰窗口，再开始教学段。", "The shared window blocks some residents from collecting. Choose staggered before starting the tutorial segment."),
    "ui.value_desk.resource_card.tutorial": ("打开物资账，比较登记库存、实际可用量和预计余量。", "Open the inventory ledger to compare registered stock, available quantities, and runway."),
    "scenario.tutorial_handover.label": ("教学班次 · 人手不足", "Tutorial Shift · Understaffed"),
    "scenario.tutorial_handover.summary": ("六名居民留在设施里，物资余量有限。阅读名单和交接目标，安排工作并处理固定冲突。", "Six residents remain in the facility with limited supplies. Review the roster and handover goals, plan work, and respond to a fixed dispute."),
    "scenario.tutorial_handover.objective.keep_people_visible.label": ("先看见在场的人", "See who is here"),
    "scenario.tutorial_handover.objective.keep_people_visible.detail": ("安排前先读居民能做什么、需要什么、正在做什么。", "Before assigning work, review residents' abilities, needs, and current actions."),
    "scenario.tutorial_handover.objective.trace_the_handover.label": ("让交接有来处", "Make the handover traceable"),
    "scenario.tutorial_handover.objective.trace_the_handover.detail": ("物资、门禁、事件回应与最终报告都要能回看。", "Keep supplies, access changes, event responses, and final reports reviewable."),
    "scenario.tutorial_handover.objective.protect_capacity.label": ("留出可调整的余地", "Keep room to adapt"),
    "scenario.tutorial_handover.objective.protect_capacity.detail": ("岗位安排是提议；居民会行动、等待、拒绝或转向互助。", "Assignments are proposals; residents may act, wait, refuse, or help one another."),
}


def main() -> None:
    with zipfile.ZipFile(BASELINE) as archive:
        text = archive.read(ENTRY).decode("utf-8-sig")
    raw = list(csv.reader(io.StringIO(text, newline=""), strict=True))
    if not raw or raw[0] != ["keys", "zh_CN", "en"]:
        raise SystemExit("unexpected baseline CSV header")
    if any(len(row) != 3 for row in raw):
        raise SystemExit("baseline contains malformed rows; refusing to overwrite")
    counts = Counter(row[0] for row in raw[1:])
    # LocaleService.load_table overwrites earlier duplicate keys; preserve last value.
    values = {row[0]: row[1:] for row in raw[1:]}
    for i, (title_zh, body_zh, title_en, body_en) in enumerate(STEPS, 1):
        values[f"tutorial.campaign.step{i:02d}.title"] = [f"{i:02d} {title_zh}", f"{i:02d} {title_en}"]
        values[f"tutorial.campaign.step{i:02d}.body"] = [body_zh, body_en]
    values.update({key: list(value) for key, value in EXTRA.items()})
    if any(not key or len(value) != 2 or not all(value) for key, value in values.items()):
        raise SystemExit("invalid or empty translation; refusing to overwrite")
    buf = io.StringIO(newline="")
    writer = csv.writer(buf, lineterminator="\n")
    writer.writerow(raw[0])
    writer.writerows((key, *value) for key, value in values.items())
    result = buf.getvalue()
    check = list(csv.reader(io.StringIO(result, newline=""), strict=True))
    if any(len(row) != 3 for row in check) or len({row[0] for row in check}) != len(check):
        raise SystemExit("output validation failed; refusing to overwrite")
    tmp_name = None
    try:
        with tempfile.NamedTemporaryFile("w", encoding="utf-8", newline="", dir=OUTPUT.parent, delete=False) as tmp:
            tmp_name = tmp.name
            tmp.write(result)
        os.replace(tmp_name, OUTPUT)
    finally:
        if tmp_name and os.path.exists(tmp_name):
            os.unlink(tmp_name)
    print(f"baseline_rows={len(raw)-1} duplicate_keys={sum(v > 1 for v in counts.values())} output_rows={len(check)-1} columns=3 unique_keys=yes")


if __name__ == "__main__":
    main()
