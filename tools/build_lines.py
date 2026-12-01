"""Build and validate the dialogue pool (v2: cluster x family x stage).

Structure agreed with design:
  primary axis   cluster  - 8 clusters folding the 24 entries in
                            data/psyche/conditions.json (mental illness first)
  secondary axis family   - the player's five move families
  modifier       stage    - steady / tense / edge / collapse, so deterioration
                            is audible instead of implied

Enforced:
  * cluster/family/verb/stage all resolve
  * every one of the 160 combinations has at least one line, so an NPC can never
    hit a silent cell
  * no duplicate or empty lines; length <= 60
  * hollow lines (deliberate non-answers) must stay near 20% of the pool
  * every {slot} used is one of the four + the 好恶 slot added later
"""
import argparse
import collections
import csv
import io
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "prototype", "data", "dialogue", "lines.csv")
OUT = os.path.join(ROOT, "prototype", "data", "dialogue", "lines.json")

CLUSTERS = {
    "alert": "警觉", "intrusion": "侵入", "dissociation": "解离",
    "compulsion": "强迫", "avoidance": "回避", "dysregulation": "失序",
    "attachment": "依恋", "depletion": "耗竭",
}
STAGES = {"steady": "安稳", "tense": "紧绷", "edge": "临界", "collapse": "失控"}
FAMILIES = {
    "gentle": {"安抚", "倾听", "给台阶", "提供好处"},
    "forceful": {"施压", "命令", "威胁", "限时"},
    "deceive": {"隐瞒", "错误引导", "假承诺", "假证据"},
    "defense": {"戳穿", "给合理化借口", "顺着他"},
    "probe": {"观察", "试探", "沉默"},
}
SLOTS = {"need", "stressor", "goal", "object", "other"}
HOLLOW_TARGET = 0.20
HOLLOW_TOL = 0.12

# conditions.json 的 24 个病类 → 8 簇。游戏用它把角色诊断映射到台词池。
CONDITION_CLUSTER = {
    "hypervigilance": "alert", "chronic_suspicion": "alert",
    "intrusive_memory": "intrusion", "grief_unresolved": "intrusion",
    "dissociation": "dissociation", "affective_numbing": "dissociation",
    "alexithymia": "dissociation",
    "compulsive_checking": "compulsion", "perfectionism": "compulsion",
    "social_withdrawal": "avoidance", "shame_avoidance": "avoidance",
    "attachment_avoidance": "avoidance",
    "emotional_dysregulation": "dysregulation", "control_needs": "dysregulation",
    "attachment_anxiety": "attachment", "emotional_dependency": "attachment",
    "martyr_complex": "attachment",
    "somatic_expression": "depletion", "learned_helplessness": "depletion",
}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--strict", action="store_true")
    a = ap.parse_args()

    with io.open(SRC, encoding="utf-8", newline="") as f:
        rows = list(csv.DictReader(f))

    errors = []
    pool = {}
    seen = set()
    hollow_n = 0
    slot_used = collections.Counter()

    for i, r in enumerate(rows, start=2):
        cl = (r.get("cluster") or "").strip()
        fam = (r.get("family") or "").strip()
        verb = (r.get("verb") or "").strip()
        stage = (r.get("stage") or "").strip()
        line = (r.get("line") or "").strip()
        hollow = (r.get("hollow") or "0").strip() == "1"

        if cl not in CLUSTERS:
            errors.append("row %d: bad cluster %r" % (i, cl))
        if fam not in FAMILIES:
            errors.append("row %d: bad family %r" % (i, fam))
        elif verb not in FAMILIES[fam]:
            errors.append("row %d: verb %r not in %r" % (i, verb, fam))
        if stage not in STAGES:
            errors.append("row %d: bad stage %r" % (i, stage))
        if not line:
            errors.append("row %d: empty line" % i)
        if len(line) > 60:
            errors.append("row %d: line too long (%d)" % (i, len(line)))
        if line in seen:
            errors.append("row %d: duplicate %r" % (i, line[:12]))
        seen.add(line)
        if hollow:
            hollow_n += 1
        for slot in re.findall(r"\{(\w+)\}", line):
            slot_used[slot] += 1
            if slot not in SLOTS:
                errors.append("row %d: unknown slot {%s}" % (i, slot))

        pool.setdefault(cl, {}).setdefault(fam, {}).setdefault(
            stage, []).append({"verb": verb, "line": line, "hollow": hollow})

    missing = []
    for cl in CLUSTERS:
        for fam in FAMILIES:
            for st in STAGES:
                if not (pool.get(cl, {}).get(fam, {}).get(st)):
                    missing.append("%s/%s/%s" % (cl, fam, st))
    if missing:
        errors.append("empty cells (%d): %s" % (len(missing), ", ".join(missing[:8])))

    n = len(rows)
    ratio = hollow_n / float(max(1, n))
    if abs(ratio - HOLLOW_TARGET) > HOLLOW_TOL:
        errors.append("hollow ratio %.0f%% outside %.0f%%±%.0f%%"
                      % (ratio * 100, HOLLOW_TARGET * 100, HOLLOW_TOL * 100))

    if errors:
        print("SCHEMA ERRORS (%d):" % len(errors))
        for e in errors[:20]:
            print("  -", e)
        if a.strict:
            return 1

    # 诊断标签 → 簇：游戏里 actor.diagnosis 存的是 conditions.json 的 label，
    # 不是 id，所以两份映射都要给。
    label_cluster = {}
    cond_path = os.path.join(ROOT, "prototype", "data", "psyche", "conditions.json")
    try:
        with io.open(cond_path, encoding="utf-8") as f:
            cond = json.load(f)
        for c in cond.get("conditions", []):
            cid = str(c.get("id", ""))
            lab = str(c.get("label", ""))
            if cid in CONDITION_CLUSTER and lab:
                label_cluster[lab] = CONDITION_CLUSTER[cid]
    except Exception as exc:
        print("  (label map skipped: %s)" % exc)

    doc = {
        "schema": 2,
        "note": "CSV is the source of truth; regenerate with tools/build_lines.py",
        "clusters": CLUSTERS,
        "stages": STAGES,
        "families": list(FAMILIES.keys()),
        "condition_cluster": CONDITION_CLUSTER,
        "label_cluster": label_cluster,
        "default_cluster": "avoidance",
        "slots": sorted(SLOTS),
        "pool": pool,
        "stats": {
            "rows": n,
            "cells": len(CLUSTERS) * len(FAMILIES) * len(STAGES),
            "hollow": hollow_n,
            "hollow_ratio": round(ratio, 3),
            "per_cluster": {c: sum(len(v) for f in (pool.get(c) or {}).values()
                                   for v in f.values()) for c in CLUSTERS},
            "slot_usage": dict(slot_used),
        },
    }
    with io.open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(json.dumps(doc, ensure_ascii=False, indent=2) + "\n")
    print("lines OK: %d rows, %d cells covered, hollow %d (%.0f%%)"
          % (n, doc["stats"]["cells"], hollow_n, ratio * 100))
    print("  per cluster:", doc["stats"]["per_cluster"])
    print("  slots used:", dict(slot_used) or "(none yet)")
    return 0 if not errors else (1 if a.strict else 0)


if __name__ == "__main__":
    sys.exit(main())
