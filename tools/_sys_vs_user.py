"""对比：人物卡放 system vs 放 user。0.5B 常常无视 system 角色，把卡片当输入复述。"""
import base64
import json
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SIDECAR = ROOT / "tools" / "chat_sidecar.py"
PY = r"C:\Program Files\Python312\python.exe"

CARD = """你是岑舟，这栋封闭设施里的一名居民。
医生给你写的诊断是过度警觉，程度 0.71。
你现在最在意的是：确认门到底锁没锁。
一提到「有人在夜里走过走廊」，你就想绕开。
你说话的样子：句子短，爱反问；说到具体时间地点时记得很准，别的都说记不清。
此刻你还撑得住，情绪不高，身体还行。
眼前这个管理者，你防着他。
你记得：昨夜听见门响，起来看了两次；他数过在册的人，比名单多一个。
不要说出诊断名称，不要承认自己在防御，不要旁白。只说你会说出口的那一句，二十五字以内。"""

PLAYER = "你讲，我听着。"
SYS_MIN = "你在扮演一个人物，只回一句他/她会说出口的话，不要旁白。"


def call(system, user, n=48, temp=0.4):
    payload = {"system": system, "user": user, "max_tokens": n, "temp": temp}
    enc = base64.b64encode(json.dumps(payload, ensure_ascii=False).encode("utf-8")).decode("ascii")
    r = subprocess.run([PY, str(SIDECAR), enc], capture_output=True, text=True,
                       encoding="utf-8", errors="replace", timeout=180)
    raw = (r.stdout or "").strip()
    if not raw:
        return ""
    try:
        d = json.loads(raw)
        if "b64" in d:
            d = json.loads(base64.b64decode(d["b64"]).decode("utf-8"))
        return d.get("text", "")
    except Exception:
        return raw[:80]


def main():
    out = []
    out.append("A 卡在 system: " + call(CARD, PLAYER))
    out.append("B 卡在 user  : " + call(SYS_MIN, CARD + "\n他说：" + PLAYER))
    out.append("C 卡在 user 无规则: " + call("", CARD + "\n他说：" + PLAYER + "\n他回一句："))
    pathlib.Path(ROOT / "deliverables" / "_sys.txt").write_text("\n".join(out), encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
