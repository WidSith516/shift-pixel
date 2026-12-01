"""角色扮演加载方式对照实验：同一批 NPC，两种提示格式，同一句玩家台词。

问的问题：
  1. 现在的"标签行"提示，模型读起来像不像人？
  2. 换成"自然语言人物卡"，同一模型能不能读出味道？
  3. 延迟、复读率、长度敏感性各是多少？

用法：python tools/persona_lab.py --out deliverables/persona_lab.json
"""
import argparse
import base64
import json
import pathlib
import statistics
import subprocess
import time

ROOT = pathlib.Path(__file__).resolve().parent.parent
SIDECAR = ROOT / "tools" / "chat_sidecar.py"
PY = r"C:\Program Files\Python312\python.exe"
# 对比实验时指向别的 GGUF（不改包里默认模型）
MODEL_OVERRIDE = ""

# ── 角色：字段与游戏里 sim 真正持有的字段一一对应 ──────────────────
PERSONAS = [
    {
        "id": "resident_02", "name": "李长治",
        "diagnosis": "社交回避", "severity": 0.62,
        "defenses": [("denial", "否认", 0.72), ("rationalization", "合理化", 0.40)],
        "goal": "把班表换掉", "tension": "被点名时说不出话",
        "fatigue": 62, "anger": 55, "sick": True,
        "trust_to_you": 0.34, "openness": 0.42,
        "memories": ["上一段被要求重做班表", "在走廊被当众点名"],
        "voice": "话说得很轻，先绕一句才落到重点；被逼急了就换成「都行」「随便」",
        "samples": ["记不清了。", "都行，你们定。", "……我能不说吗。"],
        "concrete": "班表",
    },
    {
        "id": "resident_05", "name": "岑舟",
        "diagnosis": "过度警觉", "severity": 0.71,
        "defenses": [("projection", "投射", 0.66), ("denial", "否认", 0.31)],
        "goal": "确认门到底锁没锁", "tension": "有人在夜里走过走廊",
        "fatigue": 38, "anger": 44, "sick": False,
        "trust_to_you": 0.18, "openness": 0.22,
        "memories": ["昨夜听见门响，起来看了两次", "他数过在册的人，比名单多一个"],
        "voice": "句子短，爱反问；说到具体时间地点时记得很准，别的都说记不清",
        "samples": ["门是你锁的吗。", "我数过，多一个。", "几点，我不记得。"],
        "concrete": "门",
    },
    {
        "id": "resident_07", "name": "林遥",
        "diagnosis": "依恋焦虑", "severity": 0.55,
        "defenses": [("rationalization", "合理化", 0.58), ("reaction", "反向形成", 0.35)],
        "goal": "别让这班人散掉", "tension": "没人跟她说话的时候",
        "fatigue": 47, "anger": 22, "sick": False,
        "trust_to_you": 0.66, "openness": 0.74,
        "memories": ["替夜班的人多顶了半段", "他把剩下的半份配给给了新来的人"],
        "voice": "话多，常替别人解释；越着急越说「没事」，最后才说真话",
        "samples": ["没事，真的没事。", "他今天已经顶了一班。", "……其实我有点怕。"],
        "concrete": "夜班",
    },
    {
        "id": "resident_09", "name": "胡无咎",
        "diagnosis": "情感麻木", "severity": 0.80,
        "defenses": [("avoidance", "回避", 0.70), ("denial", "否认", 0.52)],
        "goal": "别再被叫去核记录", "tension": "有人念他的编号",
        "fatigue": 71, "anger": 30, "sick": True,
        "trust_to_you": 0.12, "openness": 0.10,
        "memories": ["上段被叫去核了两遍记录", "同屋的人换了三次"],
        "voice": "几乎不用问句，回答常只有几个字；久不说话之后才补一句长的",
        "samples": ["嗯。", "随你。", "核过了。没有。"],
        "concrete": "记录",
    },
]

MOVES = [
    ("温和", "倾听", "你讲，我听着。"),
    ("激进", "威胁", "记录里怎么写，你清楚。"),
    ("针对防御", "戳穿", "别绕了。你刚才说的和昨天对不上。"),
]


# ── 格式 A：现在的标签行（与 dialogue_driver.serialize 一致）────────
def prompt_tag(p):
    lines = [
        "name: %s" % p["name"],
        "goal: %s" % p["goal"],
        "tension: %s" % p["tension"],
        "diagnosis: %s %.2f" % (p["diagnosis"], p["severity"]),
        "defence: " + ", ".join("%s:%.2f" % (d[0], d[2]) for d in p["defenses"]),
        "trust_to_interlocutor: %.2f" % p["trust_to_you"],
        "openness: %.2f" % p["openness"],
        "self_state: fatigue=%d anger=%d sick=%s"
        % (p["fatigue"], p["anger"], "yes" if p["sick"] else "no"),
        "institution: assessment=48 order=52 scrutiny=37",
        "behaviour: avoid",
    ]
    mems = p["memories"][:3]
    if mems:
        lines.append("memories: " + " / ".join(mems))
    lines.append("instruction: 以第一人称只回一句话，不超过30字，不要旁白，不要解释。")
    return " | ".join(lines)


# ── 格式 B：自然语言人物卡 ────────────────────────────────────────
def prompt_card(p):
    def trust_phrase(v):
        if v >= 0.6:
            return "还算信得过他"
        if v >= 0.3:
            return "不太确定他要什么"
        return "防着他"

    role = "你是%s，这栋封闭设施里的一名居民。" % p["name"]
    dx = "医生给你写的诊断是%s，程度 %.2f。" % (p["diagnosis"], p["severity"])
    want = "你现在最在意的是：%s。" % p["goal"]
    sore = "一提到「%s」，你就想绕开。" % p["tension"]
    voice = "你说话的样子：%s。" % p["voice"]
    state = "此刻你%s，%s，%s。" % (
        "很累" if p["fatigue"] >= 60 else "还撑得住",
        "火气压不住" if p["anger"] >= 50 else "情绪不高",
        "身上不舒服" if p["sick"] else "身体还行",
    )
    rel = "眼前这个管理者，你%s。" % trust_phrase(p["trust_to_you"])
    mem = "你记得：%s。" % "；".join(p["memories"])
    rules = ("不要说出诊断名称，不要承认自己在防御，不要旁白，不要解释。"
             "只说你会说出口的那一句，二十五字以内。")
    return "\n".join([role, dx, want, sore, voice, state, rel, mem, rules])


FORMATS = {"tag": prompt_tag, "card": prompt_card}


# ── 格式 C：要点式 + 三句示例台词（避免小模型照抄整句）──────────────
def prompt_brief(p):
    def trust_phrase(v):
        if v >= 0.6:
            return "还算信得过他"
        if v >= 0.3:
            return "不太确定他要什么"
        return "防着他"

    lines = [
        "【人物】%s，这栋封闭设施里的居民。" % p["name"],
        "【最在意】%s" % p["goal"],
        "【怕的是】%s" % p["tension"],
        "【怎么说话】%s" % p["voice"],
        "【此刻】%s · %s · %s" % (
            "很累" if p["fatigue"] >= 60 else "还撑得住",
            "火气压不住" if p["anger"] >= 50 else "情绪不高",
            "身上不舒服" if p["sick"] else "身体还行"),
        "【对管理者】%s" % trust_phrase(p["trust_to_you"]),
        "【记得】%s" % "；".join(p["memories"][:2]),
        "【不能说】诊断名称、心理学术语、旁白、解释、「对不起我刚才」这类话",
        "【他说话的样子，例】" + " / ".join("「%s」" % s for s in p["samples"]),
        "只写他会说出口的那一句，二十字以内，不要引号。",
    ]
    return "\n".join(lines)


FORMATS["brief"] = prompt_brief


# ── 格式 D：严格输入面（分节固定 + 只示范"不同人不同反应" + 必须落到具体物）──
def prompt_strict(p):
    def trust_phrase(v):
        if v >= 0.6:
            return "还算信得过他"
        if v >= 0.3:
            return "不太确定他要什么"
        return "防着他"

    lines = [
        "【人物】%s" % p["name"],
        "【他此刻】%s" % " · ".join(filter(None, [
            "很累" if p["fatigue"] >= 60 else "",
            "火气压不住" if p["anger"] >= 50 else "",
            "身上不舒服" if p["sick"] else ""])) or "还撑得住",
        "【他在意】%s｜怕的是%s" % (p["goal"], p["tension"]),
        "【他怎么说】%s" % p["voice"],
        "【这一轮要落到】%s" % p["concrete"],
        "【对管理者】%s" % trust_phrase(p["trust_to_you"]),
        "【不许】诊断名称、旁白、解释、道歉、复述下面任何一句、数字",
        "【别人怎么说（只示范不同人有不同反应，不是给他抄的）】",
        "  嘴硬的：「我没什么好说的。」",
        "  讨好的：「你说怎么办就怎么办。」",
        "  退回壳里的：「……等会儿。」",
        "只写他这一句，二十字以内。",
    ]
    return "\n".join(lines)


FORMATS["strict"] = prompt_strict


# ── 格式 E：极简（只留四行，所有约束都放在生成之后用代码查）──
def prompt_min(p):
    return "\n".join([
        "你是%s。" % p["name"],
        "你在意：%s。你怕：%s。" % (p["goal"], p["tension"]),
        "你说话：%s。" % p["voice"],
        "这一句要说到：%s。" % p["concrete"],
    ])


FORMATS["min"] = prompt_min

# 每种格式的调用参数：严格格式降温度、加停止串
FORMAT_OPTS = {
    "strict": {"temp": 0.35, "stop": ["\n", "【", "（", "他说："]},
    "min": {"temp": 0.35, "stop": ["\n", "（", "他说："]},
}


def call(model_prompt, user, max_tokens=48, temp=0.4, stop=None):
    payload = {"system": model_prompt, "user": user,
               "max_tokens": max_tokens, "temp": temp}
    if stop:
        payload["stop"] = stop
    if MODEL_OVERRIDE:
        payload["model"] = MODEL_OVERRIDE
        # 别的权重用自己内嵌的 chat template
        payload["template"] = ""
    enc = base64.b64encode(json.dumps(payload, ensure_ascii=False).encode("utf-8")).decode("ascii")
    t0 = time.time()
    r = subprocess.run([PY, str(SIDECAR), enc], capture_output=True, text=True,
                       encoding="utf-8", errors="replace", timeout=180)
    ms = int((time.time() - t0) * 1000)
    raw = (r.stdout or "").strip()
    if not raw:
        return {"ok": False, "text": "", "ms": ms, "reason": (r.stderr or "")[-120:]}
    try:
        doc = json.loads(raw)
    except Exception:
        return {"ok": False, "text": "", "ms": ms, "reason": raw[:120]}
    if "b64" in doc:
        doc = json.loads(base64.b64decode(doc["b64"]).decode("utf-8"))
    doc["ms"] = ms
    return doc


def main():
    global MODEL_OVERRIDE
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="deliverables/persona_lab.json")
    ap.add_argument("--personas", type=int, default=4)
    ap.add_argument("--model", default="", help="指定 GGUF（对比实验用）")
    ap.add_argument("--formats", default="tag,card", help="要测的提示格式，逗号分隔")
    args = ap.parse_args()
    MODEL_OVERRIDE = args.model
    want = [f.strip() for f in args.formats.split(",") if f.strip() in FORMATS]

    rows = []
    for p in PERSONAS[: args.personas]:
        for fmt_name in want:
            fmt = FORMATS[fmt_name]
            sysprompt = fmt(p)
            for fam, verb, line in MOVES:
                opts = FORMAT_OPTS.get(fmt_name, {})
                res = call(sysprompt, line, temp=opts.get("temp", 0.4),
                            stop=opts.get("stop"))
                rows.append({
                    "persona": p["name"], "persona_id": p["id"],
                    "format": fmt_name, "family": fam, "verb": verb,
                    "player": line, "system": sysprompt,
                    "out": res.get("text", ""), "ok": bool(res.get("ok", False)),
                    "ms": res.get("ms", 0), "reason": res.get("reason", ""),
                })
                print("[%s/%s/%s] %dms %s" % (p["name"], fmt_name, verb,
                                              res.get("ms", 0), res.get("text", "")[:40]))

    # 复现性：同一输入连跑两次（temp 0.4）
    same = []
    p0 = PERSONAS[0]
    for fmt_name in want:
        fmt = FORMATS[fmt_name]
        a = call(fmt(p0), MOVES[0][2])
        b = call(fmt(p0), MOVES[0][2])
        same.append({"format": fmt_name, "a": a.get("text", ""), "b": b.get("text", ""),
                     "identical": a.get("text", "") == b.get("text", "")})
        print("[repeat/%s] %s | %s" % (fmt_name, a.get("text", ""), b.get("text", "")))

    # 长度敏感性：同一句话，卡片加 3 条记忆 vs 只有 2 行
    long_p = dict(PERSONAS[1])
    long_p["memories"] = long_p["memories"] + ["上段和检修的人吵过一次", "他把工具藏在了床下",
                                               "夜里有两次门没关"]
    short_p = dict(PERSONAS[1])
    short_sys = "你是%s。%s。用一句话回答，不要解释。" % (short_p["name"], short_p["diagnosis"])
    a = call(prompt_card(long_p), MOVES[2][2])
    b = call(short_sys, MOVES[2][2])
    length = {"long_ms": a.get("ms", 0), "short_ms": b.get("ms", 0),
              "long_chars": len(prompt_card(long_p)), "short_chars": len(short_sys),
              "long_out": a.get("text", ""), "short_out": b.get("text", "")}

    ms_all = [r["ms"] for r in rows if r["ok"]]
    summary = {
        "calls": len(rows),
        "ok": sum(1 for r in rows if r["ok"]),
        "ms_median": int(statistics.median(ms_all)) if ms_all else 0,
        "ms_min": min(ms_all) if ms_all else 0,
        "ms_max": max(ms_all) if ms_all else 0,
        "chars_median": int(statistics.median([len(r["out"]) for r in rows if r["ok"]])) if ms_all else 0,
        "empty": sum(1 for r in rows if not r["ok"] or r["out"].strip() == ""),
        "repeat_same": same,
        "length": length,
    }
    out = ROOT / args.out
    out.write_text(json.dumps({"rows": rows, "summary": summary}, ensure_ascii=False,
                              indent=1), encoding="utf-8")
    print("wrote", out)
    print(json.dumps(summary, ensure_ascii=False, indent=1))


if __name__ == "__main__":
    main()
