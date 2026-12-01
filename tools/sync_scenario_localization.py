from __future__ import annotations

import csv
import io
import json
import os
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PROJECT = ROOT / "prototype"
SCENARIO_DIR = PROJECT / "data" / "scenarios"
LOCALE_PATH = PROJECT / "data" / "localization" / "ui.csv"

SCENARIO_EN = {
    "intake_standard": {
        "label": "Routine Intake",
        "summary": "A routine handover window. People already live in the building, and you have arrived to take the next shift.",
        "objectives": {
            "keep_alive": {
                "label": "Hand over a living shift",
                "detail": "Not everyone must survive, but every death must be accounted for.",
            },
            "register_stock": {
                "label": "Make the storeroom ledger real",
                "detail": "Complete a full inventory at least once, and record any difference between the ledger and physical stock.",
            },
            "no_silent_loss": {
                "label": "No unexplained losses",
                "detail": "Every shortage must be traceable to the stage where it occurred.",
            },
        },
    },
    "intake_emergency": {
        "label": "Emergency Intake",
        "summary": "The previous shift could not complete handover. More people have arrived than the rules allow, and supplies are below the permitted limit.",
        "objectives": {
            "keep_alive": {
                "label": "Get at least half the residents to the next shift",
                "detail": "Half is the hard line, not the objective.",
            },
            "triage_trace": {
                "label": "Put a name to every trade-off",
                "detail": "Record who was deferred, and who made the decision.",
            },
            "stabilize_water": {
                "label": "Restore usable drinking water",
                "detail": "Filter media is not just an inventory line; it determines whether people can drink.",
            },
        },
    },
    "intake_reduced": {
        "label": "Reduced Staffing",
        "summary": "The staffing level has not changed, but fewer people remain. Rooms are empty, while the work remains.",
        "objectives": {
            "keep_alive": {
                "label": "Do not solve staff loss by losing more people",
                "detail": "Fewer residents is not a reason for the number to keep falling.",
            },
            "empty_rooms": {
                "label": "Account for the empty rooms",
                "detail": "Seal them, repurpose them, or leave them empty. Leaving a room unused is also a decision.",
            },
            "no_silent_loss": {
                "label": "No unexplained losses",
                "detail": "Every shortage must be traceable to the stage where it occurred.",
            },
        },
    },
}

TUTORIAL_EVENT_COPY = {
    "tutorial.event.confirm": (
        "查看选中事件，继续 →",
        "Review selected event →",
    ),
    "tutorial.event.select_first": (
        "先选择固定教学事件。",
        "Select the fixed tutorial event first.",
    ),
    "tutorial.conflict.label": (
        "固定教学演练：门厅取水争议",
        "Scripted Tutorial Exercise: Vestibule Water Dispute",
    ),
    "tutorial.conflict.situation": (
        "以下为固定教学演练记录：两名居民围绕取水顺序与排班发生争执。事件由教程脚本触发，用于练习阅读来源和选择回应；不表示这两名居民在上一段真实发生了该行为。",
        "This is a fixed tutorial exercise: two residents dispute the water queue and assignments. The tutorial script triggers it to practice reading sources and choosing a response; it does not claim these residents behaved this way in the previous segment.",
    ),
    "tutorial.conflict.cause": (
        "本事件由教程脚本安排；不是从上一段行动日志推断出的唯一因果。",
        "The tutorial script places this incident here; it is not a causal finding derived from the previous segment's activity log.",
    ),
    "tutorial.conflict.decision": (
        "选择一种回应并阅读预期效果与代价。处理演练记录不会自动修复设施或补充物资。",
        "Choose a response and review its expected effects and costs. Resolving this exercise does not repair facilities or add supplies.",
    ),
    "tutorial.conflict.source": (
        "固定教学脚本：门厅取水演练",
        "Tutorial script: vestibule water exercise",
    ),
    "tutorial.conflict.limit": (
        "事件由脚本触发，不代表这两名居民的全部经历、动机或实际行为。",
        "The event is scripted; it does not represent these residents' full histories, motives, or actual conduct.",
    ),
}


def set_pair(values: dict[str, list[str]], key: str, zh: str, en: str) -> None:
    if not key or not zh.strip() or not en.strip():
        raise SystemExit(f"empty localization value: {key}")
    values[key] = [zh, en]


def main() -> None:
    with LOCALE_PATH.open("r", encoding="utf-8-sig", newline="") as source:
        raw = list(csv.reader(source, strict=True))
    if not raw or raw[0] != ["keys", "zh_CN", "en"]:
        raise SystemExit("unexpected ui.csv header")
    if any(len(row) != 3 for row in raw):
        raise SystemExit("malformed ui.csv row; refusing to write")

    ordered_keys = [row[0] for row in raw[1:]]
    if len(set(ordered_keys)) != len(ordered_keys):
        raise SystemExit("duplicate ui.csv key; refusing to write")
    values = {row[0]: row[1:] for row in raw[1:]}

    for scenario_id, english in SCENARIO_EN.items():
        path = SCENARIO_DIR / f"{scenario_id}.json"
        scenario = json.loads(path.read_text(encoding="utf-8"))
        if scenario.get("id") != scenario_id:
            raise SystemExit(f"scenario id mismatch: {path}")
        set_pair(values, f"scenario.{scenario_id}.label", str(scenario["label"]), english["label"])
        set_pair(values, f"scenario.{scenario_id}.summary", str(scenario["summary"]), english["summary"])

        objectives = {str(row["id"]): row for row in scenario.get("objectives", [])}
        if set(objectives) != set(english["objectives"]):
            raise SystemExit(f"objective keys do not match translations: {scenario_id}")
        for objective_id, objective in objectives.items():
            translations = english["objectives"][objective_id]
            base = f"scenario.{scenario_id}.objective.{objective_id}"
            set_pair(values, base + ".label", str(objective["label"]), translations["label"])
            detail = str(objective.get("detail", ""))
            if detail:
                set_pair(values, base + ".detail", detail, translations["detail"])

    tutorial_scenario = json.loads((SCENARIO_DIR / "tutorial_handover.json").read_text(encoding="utf-8"))
    set_pair(
        values,
        "scenario.tutorial_handover.summary",
        str(tutorial_scenario["summary"]),
        "An interim handover. Six residents remain in the facility with limited supplies. Review the roster, tasks, and access before planning the next segment. A fixed scripted exercise appears after the first segment to practice reading sources and choosing a response; it is not a factual replay of the preceding simulation.",
    )
    values.update({key: list(value) for key, value in TUTORIAL_EVENT_COPY.items()})
    for key, pair in values.items():
        if not key or len(pair) != 2 or not all(str(part).strip() for part in pair):
            raise SystemExit(f"invalid translation row: {key}")

    for key in values:
        if key not in ordered_keys:
            ordered_keys.append(key)
    output = io.StringIO(newline="")
    writer = csv.writer(output, lineterminator="\n")
    writer.writerow(raw[0])
    writer.writerows((key, *values[key]) for key in ordered_keys)
    result = output.getvalue()
    check = list(csv.reader(io.StringIO(result, newline=""), strict=True))
    keys = [row[0] for row in check[1:]]
    if any(len(row) != 3 for row in check) or len(keys) != len(set(keys)):
        raise SystemExit("output validation failed; refusing to write")

    temp_name = None
    try:
        with tempfile.NamedTemporaryFile("w", encoding="utf-8", newline="", dir=LOCALE_PATH.parent, delete=False) as temp:
            temp_name = temp.name
            temp.write(result)
        os.replace(temp_name, LOCALE_PATH)
    finally:
        if temp_name and os.path.exists(temp_name):
            os.unlink(temp_name)
    print(f"scenario_count={len(SCENARIO_EN)} localization_rows={len(keys)} unique_keys=yes columns=3")


if __name__ == "__main__":
    main()
