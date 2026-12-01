"""参数矩阵实跑：同一批人物卡，换采样参数看回话质量。

为什么要跑这个：
  "兼容参数生成"不是把参数传下去就算完。Qwen2.5-1.5B 在 temp 1.0 / top_p .95 下
  会从"短句"滑到"解释文"；在 top_p .6 / top_k 10 下又会退成单字重复。
  这些差别只能实测，不能靠读文档。

两种模式：
  --fixed    固定 5 组（默认档 / 低温 / 高温 / 窄核 / 宽核+惩罚）
  --random N 在合法区间里随机抽 N 组（"还原为随机检验"：不看单点，看分布）

走的通道与游戏完全一致：base64 载荷 → tools/chat_sidecar.py → llama.cpp。
所以这里测出来的就是实机行为，不是另写一条捷径。

产物：deliverables/param_sweep.json（含每条的原文与拒收原因）
"""
import argparse
import base64
import json
import os
import random
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SIDE = os.path.join(ROOT, "tools", "chat_sidecar.py")
OUT = os.path.join(ROOT, "deliverables", "param_sweep.json")

PERSONAS = [
    {"id": "lcz", "name": "李长治", "voice": "几乎不带语气词，句子短，常说半句就停",
     "tics": ["都行", "说不清"], "care": "先把水弄回来", "limit": 12,
     "samples": ["记不清了。", "都行，你们定。", "……我能不说吗。"]},
    {"id": "ly", "name": "林遥", "voice": "话多，爱用语气词，说急了会重复",
     "tics": ["没事", "真的", "你别走"], "care": "别让人看出来我在怕", "limit": 20,
     "samples": ["真的没事，你别管我。", "我就在这儿，你别走。"]},
    {"id": "cz", "name": "岑舟", "voice": "句子压得很短，常先反问一句",
     "tics": ["嗯", "随你"], "care": "把门锁的事揭过去", "limit": 10,
     "samples": ["嗯。", "门是我锁的吗？"]},
    {"id": "hwj", "name": "胡无咎", "voice": "语气平，像在念一份记录",
     "tics": ["大概", "记不得", "反正"], "care": "别被当成那个人", "limit": 8,
     "samples": ["我不记得了。", "反正不是我。"]},
]

MOVES = ["我听说你昨晚不在岗。", "水明天就没了。", "你为什么把班表改了？"]

ENV = "水快没了，桶底只剩一层泥；屋里的味道压不住"

SETS = [
    {"id": "A_default", "temp": 0.72, "top_p": 0.85, "top_k": 30, "repeat_penalty": 1.08},
    {"id": "B_cold", "temp": 0.45, "top_p": 0.85, "top_k": 30, "repeat_penalty": 1.08},
    {"id": "C_hot", "temp": 1.0, "top_p": 0.95, "top_k": 40, "repeat_penalty": 1.05},
    {"id": "D_narrow", "temp": 0.65, "top_p": 0.6, "top_k": 10, "repeat_penalty": 1.1},
    {"id": "E_wide", "temp": 0.85, "top_p": 0.98, "top_k": 80, "repeat_penalty": 1.2},
]

BAD_META = ("对不起，我刚才", "作为", "不超过", "【人物】", "instruction", "diagnosis",
            "<|system|>", "<|user|>", "他说", "她说")


def card(p):
    return "\n".join([
        "【人物】%s，这栋封闭设施里的居民。" % p["name"],
        "【说话】%s；口癖：%s（至多用其中一个）；一句不超过 %d 字" % (
            p["voice"], "、".join(p["tics"]), p["limit"]),
        "【最在意】%s" % p["care"],
        "【处境】%s" % ENV,
        "【不许】旁白、解释、道歉、数字、引号；不要每句都用口癖",
        "【他的语域，例】" + " / ".join("「%s」" % s for s in p["samples"]),
        "只写他会说出口的那一句，%d 字以内。" % p["limit"],
    ]).replace("\n", "。")


def ask(system, user, params):
    payload = {"system": system, "user": user, "task": "sweep", "params": params}
    b = base64.b64encode(json.dumps(payload, ensure_ascii=False).encode("utf-8")).decode("ascii")
    t0 = time.time()
    r = subprocess.run([sys.executable, SIDE, b], capture_output=True, text=True, timeout=240)
    ms = int((time.time() - t0) * 1000)
    out = (r.stdout or "").strip().splitlines()
    if not out:
        return {"ok": False, "reason": "sidecar no output", "ms": ms, "text": ""}
    try:
        env = json.loads(out[-1])
        doc = json.loads(base64.b64decode(env["b64"]).decode("utf-8"))
    except Exception as exc:
        return {"ok": False, "reason": "decode %s" % exc, "ms": ms, "text": ""}
    doc["ms"] = doc.get("ms", ms)
    return doc


def judge(text, user, p):
    """和游戏同一套门禁的简化版：这里只判断"能不能上屏"。"""
    t = (text or "").strip()
    if not t:
        return False, "空"
    if len(t) > 40:
        return False, "太长"
    if user and (t == user or user in t):
        return False, "复述输入"
    if any(b in t for b in BAD_META):
        return False, "元话术"
    if t.startswith("他") or t.startswith("她") or t.startswith("对方"):
        return False, "旁白"
    if "“" in t or "”" in t:
        return False, "引号"
    if any(s == t for s in p["samples"]):
        return False, "照抄例句"
    digits = sum(ch.isdigit() for ch in t)
    if digits:
        return False, "数字"
    return True, "ok"


def tic_hit(text, p):
    return sum(1 for t in p["tics"] if t in (text or ""))


def run_case(p, move, params, tag):
    res = ask(card(p), move, params)
    text = str(res.get("text", ""))
    ok, why = judge(text, move, p)
    return {"set": tag, "persona": p["id"], "move": move, "text": text,
            "ok": ok, "why": why, "ms": int(res.get("ms", 0)),
            "tic": tic_hit(text, p), "params": res.get("params", {}),
            "dropped": res.get("dropped", []),
            "sidecar_ok": bool(res.get("ok", False)),
            "reason": str(res.get("reason", ""))}


def report(rows, title):
    n = len(rows)
    ok = sum(1 for r in rows if r["ok"])
    tics = sum(1 for r in rows if r["tic"] > 0)
    ms = sorted(r["ms"] for r in rows)
    med = ms[len(ms) // 2] if ms else 0
    print("%-12s ok %2d/%2d  tic %2d/%2d  median %5dms" % (title, ok, n, tics, n, med))
    return {"n": n, "ok": ok, "tic": tics, "median_ms": med}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--random", type=int, default=0, help="随机抽样组数")
    ap.add_argument("--random-seed", type=int, default=0)
    ap.add_argument("--out", default=OUT)
    args = ap.parse_args()

    rows = []
    summary = {"fixed": {}, "random": {}, "at": time.strftime("%Y-%m-%d %H:%M:%S")}

    print("== fixed grid ==")
    for si, st in enumerate(SETS):
        params = {k: st[k] for k in ("temp", "top_p", "top_k", "repeat_penalty")}
        got = []
        for pi, p in enumerate(PERSONAS):
            move = MOVES[(si + pi) % len(MOVES)]
            r = run_case(p, move, params, st["id"])
            rows.append(r)
            got.append(r)
            print("  %-10s %-6s %-5s %s" % (st["id"], p["id"], "OK " if r["ok"] else r["why"],
                                            r["ms"]))
        summary["fixed"][st["id"]] = report(got, st["id"])

    if args.random > 0:
        rng = random.Random(args.random_seed or int(time.time()))
        print("== random %d (seed=%d) ==" % (args.random, rng.randrange(1 << 30)))
        got = []
        for i in range(args.random):
            params = {"temp": round(rng.uniform(0.3, 1.1), 2),
                      "top_p": round(rng.uniform(0.6, 0.98), 2),
                      "top_k": rng.choice([10, 20, 30, 40, 60, 80]),
                      "repeat_penalty": round(rng.uniform(1.0, 1.25), 2),
                      "seed": rng.randrange(1, 1 << 20)}
            p = rng.choice(PERSONAS)
            move = rng.choice(MOVES)
            r = run_case(p, move, params, "R_%02d" % i)
            rows.append(r)
            got.append(r)
            print("  R_%02d %-6s %s %s" % (i, p["id"], "OK " if r["ok"] else r["why"],
                                           json.dumps(params)))
        summary["random"] = report(got, "random")
        summary["random_params_seed"] = args.random_seed

    doc = {"summary": summary, "rows": rows}
    with open(args.out, "w", encoding="utf-8") as f:
        json.dump(doc, f, ensure_ascii=False, indent=2)
    print("\nwrote", os.path.relpath(args.out, ROOT))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
