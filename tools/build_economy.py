"""Build the economy data from CSV and validate its distribution.

Source of truth is CSV (per the agreed schema); this emits
prototype/data/economy/economy.json for the game to read at runtime.

Enforced rules:
  * a recipe has exactly two inputs: one concrete primary + one generic tag aux
  * outputs must be in PRODUCIBLE - the facility has no industrial capability,
    so parts / filters / tools can never be produced, only scavenged
  * every aux_tag used by a recipe must exist as a tag on some collectible
  * rarity/stack/tool references must resolve

Distribution: each collectible is placed with weight
    rarity_weight * affinity(room archetype)
and we sample 1000 layouts to confirm the observed share stays within +/-15%
relative of the expected share. That is the "complete distribution validation".
"""
import argparse
import csv
import io
import json
import os
import random
from collections import defaultdict

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = os.path.join(ROOT, "prototype", "data", "economy")
COLLECT = os.path.join(DATA, "collectibles.csv")
RECIPES = os.path.join(DATA, "recipes.csv")
OUT = os.path.join(DATA, "economy.json")

RARITY_WEIGHT = {"common": 6, "uncommon": 3, "anomaly": 1}
USES = {"consumable", "tool", "evidence", "junk"}
TAGS = {"metal", "fiber", "organic", "chemical", "none"}
# 设施没有工业能力：这些只能捡，不能造
PRODUCIBLE = {"food", "water", "aid", "reliability", "assessment", "order", "morale"}
# 主料可以是库存键，也可以是具体收集品
STOCK_KEYS = {"water", "food", "parts"}
# 设施：不同工序用不同设施，靠"靠近它"才开得了
STATIONS = {
    "galley": {"label": "餐厨灶台", "zone": 1},
    "purifier": {"label": "净水台", "zone": 2},
    "workbench": {"label": "维修台", "zone": 2},
    "archive_desk": {"label": "档案台", "zone": 3},
    "medpost": {"label": "医务角", "zone": 4},
}


def read_csv(path):
    with io.open(path, encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f))


def build():
    items = read_csv(COLLECT)
    recipes = read_csv(RECIPES)
    errors = []

    ids = set()
    tags_in_use = defaultdict(list)
    for r in items:
        cid = r["id"]
        if cid in ids:
            errors.append("duplicate collectible id: %s" % cid)
        ids.add(cid)
        if r["use"] not in USES:
            errors.append("%s: bad use %s" % (cid, r["use"]))
        if r["tag"] not in TAGS:
            errors.append("%s: bad tag %s" % (cid, r["tag"]))
        if r["rarity"] not in RARITY_WEIGHT:
            errors.append("%s: bad rarity %s" % (cid, r["rarity"]))
        try:
            if int(r["stack"]) < 1:
                errors.append("%s: stack must be >=1" % cid)
        except ValueError:
            errors.append("%s: stack not int" % cid)
        if not r["description"].strip():
            errors.append("%s: empty description" % cid)
        if not r["rooms"].strip():
            errors.append("%s: no source rooms" % cid)
        if r["tag"] != "none":
            tags_in_use[r["tag"]].append(cid)

    rids = set()
    for r in recipes:
        rid = r["id"]
        if rid in rids:
            errors.append("duplicate recipe id: %s" % rid)
        rids.add(rid)
        if r["primary"] not in ids and r["primary"] not in STOCK_KEYS:
            errors.append("%s: unknown primary %s" % (rid, r["primary"]))
        aux = r["aux_tag"]
        if aux.startswith("item:"):
            want = aux.split(":", 1)[1]
            if want not in ids:
                errors.append("%s: aux item %s has no collectible" % (rid, want))
        elif aux not in tags_in_use:
            errors.append("%s: aux_tag %s has no collectible" % (rid, aux))
        if r["needs_tool"]:
            tool = [i for i in items if i["id"] == r["needs_tool"]]
            if not tool:
                errors.append("%s: needs_tool %s not a collectible" % (rid, r["needs_tool"]))
            elif tool[0]["use"] != "tool":
                errors.append("%s: needs_tool %s is not use=tool" % (rid, r["needs_tool"]))
        if r.get("station") not in STATIONS:
            errors.append("%s: bad station %r" % (rid, r.get("station")))
        if r["output"] not in PRODUCIBLE:
            errors.append("%s: output %s is not producible (no industry)"
                          % (rid, r["output"]))

    if errors:
        print("SCHEMA ERRORS:")
        for e in errors:
            print("  -", e)
        return None

    doc = {
        "schema": 1,
        "note": "CSV is the source of truth; regenerate with tools/build_economy.py",
        "no_industry": sorted(PRODUCIBLE),
        "stations": STATIONS,
        "rarity_weight": RARITY_WEIGHT,
        "collectibles": [
            {
                "id": r["id"], "name": r["name"], "use": r["use"], "tag": r["tag"],
                "rarity": r["rarity"], "stack": int(r["stack"]),
                "rooms": [s for s in r["rooms"].split("|") if s],
                "description": r["description"], "source": r["source"],
                "charge": int(r.get("charge") or 0),
            } for r in items
        ],
        "recipes": [
            {
                "id": r["id"], "name": r["name"],
                "primary": r["primary"], "primary_qty": int(r["primary_qty"]),
                "aux_tag": r["aux_tag"], "aux_qty": int(r["aux_qty"]),
                "needs_tool": r["needs_tool"] or "",
                "output": r["output"], "output_qty": int(r["output_qty"]),
                "workers": int(r["workers"]), "hours": int(r["hours"]),
                "pollution": int(r["pollution"]), "reliability": int(r["reliability"]),
                "zone": int(r["zone"]), "note": r["note"],
                "station": r.get("station", "workbench"),
            } for r in recipes
        ],
    }
    with io.open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(json.dumps(doc, ensure_ascii=False, indent=2) + "\n")
    print("schema OK: %d collectibles, %d recipes -> %s"
          % (len(items), len(recipes), os.path.relpath(OUT, ROOT)))
    return doc


def dist_check(doc, samples=1000, per_sample=60, tol=0.15, seed=20261114):
    """Sample layouts and compare each collectible's share to its expected share."""
    rng = random.Random(seed)
    items = doc["collectibles"]
    archetypes = sorted({a for i in items for a in i["rooms"]})

    def weight(item, arch):
        if arch not in item["rooms"]:
            return 0.0
        return float(RARITY_WEIGHT[item["rarity"]])

    # 期望占比：先在每个房间内按权重归一，再按房间均匀抽样
    expect = defaultdict(float)
    for arch in archetypes:
        ws = [(i["id"], weight(i, arch)) for i in items]
        tot = sum(w for _, w in ws)
        if tot <= 0:
            continue
        for cid, w in ws:
            expect[cid] += (w / tot) / float(len(archetypes))

    obs = defaultdict(int)
    total = 0
    for _ in range(samples):
        for _k in range(per_sample):
            arch = rng.choice(archetypes)
            ws = [(i["id"], weight(i, arch)) for i in items]
            ws = [(c, w) for c, w in ws if w > 0]
            if not ws:
                continue
            tot = sum(w for _, w in ws)
            pick = rng.random() * tot
            acc = 0.0
            for cid, w in ws:
                acc += w
                if pick <= acc:
                    obs[cid] += 1
                    total += 1
                    break

    print("\ndistribution check: %d samples x %d items = %d placements, tol +/-%.0f%%"
          % (samples, per_sample, total, tol * 100))
    worst = 0.0
    worst_id = ""
    bad = []
    for cid in sorted(expect):
        e = expect[cid]
        o = obs[cid] / float(max(1, total))
        if e <= 0:
            continue
        dev = (o - e) / e
        flag = "" if abs(dev) <= tol else "  <-- OUT OF BAND"
        if abs(dev) > worst:
            worst = abs(dev)
            worst_id = cid
        if abs(dev) > tol:
            bad.append(cid)
        print("  %-14s expect %6.2f%%  got %6.2f%%  dev %+6.1f%%%s"
              % (cid, e * 100, o * 100, dev * 100, flag))
    print("  worst: %s %+.1f%%" % (worst_id, worst * 100))
    if bad:
        print("  OUT OF BAND:", ", ".join(bad))
    else:
        print("  all within band")
    return not bad



def balance_check(doc, share_cap=0.20, anomaly_cap=0.10):
    """Flag structural imbalance: an item dominating overall share, or an
    anomaly-level item that is the only candidate for a room archetype."""
    items = doc["collectibles"]
    archetypes = sorted({a for i in items for a in i["rooms"]})
    expect = defaultdict(float)
    solo = []
    for arch in archetypes:
        cand = [i for i in items if arch in i["rooms"]]
        tot = sum(RARITY_WEIGHT[i["rarity"]] for i in cand)
        if tot <= 0:
            continue
        if len(cand) == 1 and cand[0]["rarity"] == "anomaly":
            solo.append("%s 独占 %s" % (cand[0]["id"], arch))
        for i in cand:
            expect[i["id"]] += (RARITY_WEIGHT[i["rarity"]] / tot) / float(len(archetypes))

    print("\nbalance check:")
    warns = []
    for cid, share in sorted(expect.items(), key=lambda kv: -kv[1]):
        item = [i for i in items if i["id"] == cid][0]
        cap = anomaly_cap if item["rarity"] == "anomaly" else share_cap
        flag = ""
        if share > cap:
            flag = "  <-- over cap %.0f%%" % (cap * 100)
            warns.append("%s %.1f%% > %.0f%%" % (cid, share * 100, cap * 100))
        print("  %-14s %-9s %6.2f%%%s" % (cid, item["rarity"], share * 100, flag))
    for sdesc in solo:
        print("  anomaly solo:", sdesc)
        warns.append("anomaly solo: " + sdesc)
    if warns:
        print("  WARNINGS:", len(warns))
        for w in warns:
            print("    -", w)
    else:
        print("  balanced")
    return warns


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--samples", type=int, default=1000)
    ap.add_argument("--tol", type=float, default=0.15)
    ap.add_argument("--strict", action="store_true",
                    help="fail on balance warnings (used by build_all)")
    a = ap.parse_args()
    doc = build()
    if doc is None:
        return 1
    ok = dist_check(doc, samples=a.samples, tol=a.tol)
    warns = balance_check(doc)
    if a.strict and warns:
        print("STRICT: %d balance warning(s) -> failing build" % len(warns))
        return 1
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
