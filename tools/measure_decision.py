"""Measure what the ONNX scorer actually changes, instead of asserting it.

Two arms, same candidate pools, same actors:

  template  the shipped fallback - pick = hash(verb + family) % pool
            => the choice cannot depend on who is being asked
  onnx      the sidecar scores the pool against a 6-field session context
            => the choice can depend on diagnosis, defences, state, relation

Reported metrics:
  reachable   how many distinct lines each arm can produce across the sample
  sensitivity for a fixed (family, verb), how often the pick changes when the
              actor changes. Template is 0% by construction; that is the whole
              point of the comparison
  agreement   how often the two arms pick the same line (not a quality metric,
              just context)
"""
import base64
import json
import os
import subprocess
import sys
from collections import defaultdict

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WIN = os.path.join(ROOT, "deliverables", "SHIFT_Windows_v0.4")
PY = os.path.join(WIN, "runtime", "python.exe")
SIDE = os.path.join(WIN, "tools", "onnx_sidecar.py")
MODEL = os.path.join(WIN, "models", "laya.dyn.int8.onnx")
TOK = os.path.join(WIN, "models", "tokenizer")

FAMILIES = ["gentle", "forceful", "defense"]

ACTORS = [
    {"id": "a1", "name": "李长治", "goal": "把班表换掉",
     "diagnosis": "社交回避", "severity": 0.62,
     "tension": "被点名时说不出话",
     "defenses": {"denial": 0.72, "rationalization": 0.40},
     "state": {"fatigue": 62, "anger": 55, "sick": True, "relation": 0.35}},
    {"id": "a2", "name": "林遥", "goal": "把配给数目对平",
     "diagnosis": "强迫性检查", "severity": 0.55,
     "tension": "数字对不上就坐不住",
     "defenses": {"rationalization": 0.66},
     "state": {"fatigue": 30, "anger": 20, "sick": False, "relation": 0.60}},
    {"id": "a3", "name": "岑舟", "goal": "让别人别再来找他",
     "diagnosis": "情感依赖", "severity": 0.71,
     "tension": "怕被留下又怕被靠近",
     "defenses": {"reaction": 0.58, "avoidance": 0.50},
     "state": {"fatigue": 48, "anger": 35, "sick": False, "relation": -0.10}},
]


def load_pool():
    with open(os.path.join(ROOT, "prototype", "data", "dialogue", "lines.json"),
              encoding="utf-8") as f:
        return json.load(f)["pool"]


def pool_for(pool, actor, family):
    """Same rule the game uses: defence stack order first, cap 6."""
    order = list(actor["defenses"].keys())
    for d in ("denial", "rationalization", "avoidance", "projection",
              "displacement", "reaction"):
        if d not in order:
            order.append(d)
    out = []
    for d in order:
        rows = (pool.get(d) or {}).get(family) or []
        for r in rows:
            out.append({"defense": d, "verb": r["verb"], "line": r["line"]})
        if len(out) >= 6:
            break
    return out


def template_pick(cands, verb, family):
    idx = abs(hash(verb + family)) % len(cands)
    return cands[idx]["line"]


def context_of(actor):
    return {
        "name": actor["name"], "goal": actor["goal"],
        "tension": actor["tension"],
        "diagnosis": actor["diagnosis"],
        "severity": actor["severity"],
        "defence": " / ".join("%s %.2f" % (k, v)
                              for k, v in actor["defenses"].items()),
        "relation": actor["state"]["relation"],
        "fatigue": actor["state"]["fatigue"],
        "anger": actor["state"]["anger"],
        "sick": actor["state"]["sick"],
    }


def onnx_pick(cands, actor, family):
    payload = {
        "model_path": MODEL,
        "tokenizer_dir": TOK,
        "instructions": "根据他的目标、张力、诊断、防御与当前状态，选出他此刻最可能给出的反应",
        "options": [c["line"] for c in cands],
        "state": context_of(actor),
        "qtype": 0,
    }
    b = base64.b64encode(json.dumps(payload, ensure_ascii=False).encode()).decode()
    r = subprocess.run([PY, SIDE, b], capture_output=True, text=True, timeout=900)
    if r.returncode != 0 or not r.stdout.strip():
        return None, (r.stderr or "")[:200]
    doc = json.loads(r.stdout.strip())
    if not doc.get("ok"):
        return None, doc.get("reason", "")
    return cands[int(doc["index"])]["line"], ""


def main():
    if not os.path.exists(PY):
        print("runtime missing:", PY)
        return 1
    pool = load_pool()
    rows = []
    reachable = {"template": set(), "onnx": set()}
    by_key = defaultdict(lambda: {"template": [], "onnx": []})

    for fam in FAMILIES:
        for actor in ACTORS:
            cands = pool_for(pool, actor, fam)
            if not cands:
                continue
            verb = cands[0]["verb"]
            t = template_pick(cands, verb, fam)
            o, err = onnx_pick(cands, actor, fam)
            reachable["template"].add(t)
            if o:
                reachable["onnx"].add(o)
            by_key[(fam, verb)]["template"].append(t)
            by_key[(fam, verb)]["onnx"].append(o)
            rows.append((fam, actor["name"], len(cands), t, o, err))

    print("\n%-9s %-8s %4s %-30s %-30s" % ("family", "actor", "n", "template", "onnx"))
    for fam, name, n, t, o, err in rows:
        print("%-9s %-8s %4d %-30s %-30s" % (fam, name, n, t[:28],
                                             (o or ("ERR:" + err))[:28]))

    def sensitivity(arm):
        changed = 0
        total = 0
        for (_fam, _verb), d in by_key.items():
            vals = [v for v in d[arm] if v]
            if len(vals) < 2:
                continue
            total += 1
            if len(set(vals)) > 1:
                changed += 1
        return changed, total

    # 固定池对照：所有角色用同一个候选池，隔离掉"池长变化"这个混杂变量。
    # 这一组才是真正的上下文敏感性测试。
    fixed_key = defaultdict(lambda: {"template": [], "onnx": []})
    for fam in FAMILIES:
        base = pool_for(pool, ACTORS[0], fam)
        if not base:
            continue
        verb = base[0]["verb"]
        for actor in ACTORS:
            t = template_pick(base, verb, fam)
            o, _err = onnx_pick(base, actor, fam)
            fixed_key[(fam, verb)]["template"].append(t)
            fixed_key[(fam, verb)]["onnx"].append(o)

    def fixed_sensitivity(arm):
        changed = 0
        total = 0
        for (_fam, _verb), d in fixed_key.items():
            vals = [v for v in d[arm] if v]
            if len(vals) < 2:
                continue
            total += 1
            if len(set(vals)) > 1:
                changed += 1
        return changed, total

    ftc, ftt = fixed_sensitivity("template")
    foc, fot = fixed_sensitivity("onnx")

    tc, tt = sensitivity("template")
    oc, ot = sensitivity("onnx")
    agree = sum(1 for r in rows if r[4] and r[3] == r[4])
    got = sum(1 for r in rows if r[4])

    print("\n== summary ==")
    print("samples               %d (model answered %d)" % (len(rows), got))
    print("reachable lines       template %d   onnx %d"
          % (len(reachable["template"]), len(reachable["onnx"])))
    print("context sensitivity   template %d/%d   onnx %d/%d"
          % (tc, tt, oc, ot))
    print("same pick as template %d/%d" % (agree, got))
    print("\nfixed-pool arm (same candidates for every actor):")
    print("  context sensitivity  template %d/%d   onnx %d/%d"
          % (ftc, ftt, foc, fot))
    print("\nreading: sensitivity = for a fixed (family, verb), how often the "
          "chosen line changes when the actor changes.")
    print("with a fixed pool the template cannot move (hash ignores the actor), "
          "so any onnx change comes from the context alone.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
