"""候选择句实验：台词由人手写，选择交给 laya（322M 决策模型）。

为什么做这个：
  HakuChat 0.5B 生成的中文会掺进指令残片、复读，不能直接上屏。
  但项目里本来就有 laya——它不是生成器，是**候选打分器**，正好可以承担"这一句该由谁来说"。
  如果它能在同一组候选里按人物挑出不同的话，那"手感"这件事就有救，不必等换模型。

用法：python tools/select_lab.py --out deliverables/select_lab.json
"""
import argparse
import base64
import json
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SIDECAR = ROOT / "tools" / "onnx_sidecar.py"
PY = ROOT / "research" / "chinese-jev" / ".venv-laya" / "Scripts" / "python.exe"
MODEL = ROOT / "research" / "chinese-jev" / "deploy" / "laya.dyn.int8.onnx"
TOK = ROOT / "research" / "chinese-jev" / "models" / "CJ-Medical" / "tokenizer"

PERSONAS = [
    {"key": "李长治", "goal": "把班表换掉", "tension": "被点名时说不出话",
     "diagnosis": "社交回避 0.62", "defence": "denial 0.72, rationalization 0.40",
     "fatigue": 62, "anger": 55, "sick": "yes", "trust": 0.34},
    {"key": "岑舟", "goal": "确认门到底锁没锁", "tension": "有人在夜里走过走廊",
     "diagnosis": "过度警觉 0.71", "defence": "projection 0.66, denial 0.31",
     "fatigue": 38, "anger": 44, "sick": "no", "trust": 0.18},
    {"key": "林遥", "goal": "别让这班人散掉", "tension": "没人跟她说话的时候",
     "diagnosis": "依恋焦虑 0.55", "defence": "rationalization 0.58, reaction 0.35",
     "fatigue": 47, "anger": 22, "sick": "no", "trust": 0.66},
    {"key": "胡无咎", "goal": "别再被叫去核记录", "tension": "有人念他的编号",
     "diagnosis": "情感麻木 0.80", "defence": "avoidance 0.70, denial 0.52",
     "fatigue": 71, "anger": 30, "sick": "yes", "trust": 0.12},
]

# 每组 4 句：退让 / 反问 / 退回壳里 / 顶回去。人手写，模型只挑。
CANDIDATES = {
    "倾听": [
        "行，我说。",
        "你想听哪一段？",
        "说了也没用。",
        "……你等会儿。",
    ],
    "威胁": [
        "我知道了。",
        "你说了算。",
        "记就记吧。",
        "别拿记录压我。",
    ],
    "戳穿": [
        "我没绕。",
        "……你怎么知道。",
        "那不叫对不上。",
        "行，是我改的。",
    ],
}

MOVES = ["倾听", "威胁", "戳穿"]


def score(state, options, instructions):
    payload = {
        "model_path": str(MODEL), "tokenizer_dir": str(TOK),
        "options": options, "state": state, "instructions": instructions,
    }
    enc = base64.b64encode(json.dumps(payload, ensure_ascii=False).encode("utf-8")).decode("ascii")
    r = subprocess.run([str(PY), str(SIDECAR), enc], capture_output=True, text=True,
                       encoding="utf-8", errors="replace", timeout=180)
    raw = (r.stdout or "").strip()
    if not raw:
        return {"ok": False, "reason": (r.stderr or "")[-200:]}
    try:
        return json.loads(raw)
    except Exception:
        return {"ok": False, "reason": raw[:200]}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="deliverables/select_lab.json")
    args = ap.parse_args()
    rows = []
    for p in PERSONAS:
        for move in MOVES:
            opts = CANDIDATES[move]
            state = {
                "name": p["key"], "goal": p["goal"], "tension": p["tension"],
                "diagnosis": p["diagnosis"], "defence": p["defence"],
                "trust_to_interlocutor": "%.2f" % p["trust"],
                "self_state": "fatigue=%d anger=%d sick=%s" % (p["fatigue"], p["anger"], p["sick"]),
                "event": "管理者说：%s" % move, "behaviour": "avoid",
            }
            res = score(state, opts, "pick the reply that fits this resident")
            idx = res.get("index", -1)
            rows.append({"persona": p["key"], "move": move, "options": opts,
                         "index": idx,
                         "picked": opts[idx] if isinstance(idx, int) and 0 <= idx < len(opts) else "",
                         "logits": res.get("logits", []),
                         "ok": bool(res.get("ok", False)), "reason": res.get("reason", "")})
            print("%s / %s -> %s" % (p["key"], move, rows[-1]["picked"]))
    out = ROOT / args.out
    out.write_text(json.dumps(rows, ensure_ascii=False, indent=1), encoding="utf-8")
    print("wrote", out)
    # 统计：同一组候选在不同人物上是否被选出不同结果
    for move in MOVES:
        picks = [r["picked"] for r in rows if r["move"] == move]
        print("%s: %d distinct / %d" % (move, len(set(picks)), len(picks)))


if __name__ == "__main__":
    sys.exit(main())
