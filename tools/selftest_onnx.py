"""Self-contained inference self-test used by 诊断.bat.

It answers one question with evidence: can this extracted folder actually run the
model, or will the game fall back to templates? It resolves everything relative
to itself (the extracted root), which is exactly how the game resolves paths, so
a pass here means the game's _make_client() will also succeed.
"""
import base64
import json
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)  # extracted root (tools/ -> ..)


def main():
    py = os.path.join(ROOT, "runtime", "python.exe")
    side = os.path.join(ROOT, "tools", "onnx_sidecar.py")
    model = os.path.join(ROOT, "models", "laya.dyn.int8.onnx")
    tok = os.path.join(ROOT, "models", "tokenizer")

    print("== 推理自检 ==")
    for label, p in (("python", py), ("sidecar", side),
                     ("model", model), ("tokenizer", tok)):
        ok = os.path.exists(p)
        print("  %-10s %s  %s" % (label, "OK  " if ok else "MISS", p))
        if not ok:
            print("\n结论：缺少 %s，游戏会退回本地模板。" % label)
            return 1

    payload = {
        "model_path": model,
        "tokenizer_dir": tok,
        "instructions": "选择他此刻最可能的反应",
        "options": ["否认后改口", "岔开话题", "推给夜班", "沉默"],
        "state": {"name": "李长治", "goal": "把班表换掉",
                  "diagnosis": "社交回避", "relation": 0.35,
                  "fatigue": 62, "anger": 55},
        "qtype": 0,
    }
    b = base64.b64encode(json.dumps(payload, ensure_ascii=False).encode()).decode()
    try:
        r = subprocess.run([py, side, b], capture_output=True, text=True, timeout=900)
    except Exception as exc:
        print("\n结论：侧车无法启动：%s" % exc)
        return 1

    out = (r.stdout or "").strip()
    if not out:
        print("\n结论：侧车没有输出。stderr 前 300 字：")
        print((r.stderr or "")[:300])
        return 1
    print("\n  侧车输出: %s" % out[:240])
    try:
        doc = json.loads(out)
    except Exception:
        print("\n结论：输出不是 JSON。")
        return 1
    if not doc.get("ok"):
        print("\n结论：模型拒绝运行 —— %s" % doc.get("reason", "?"))
        return 1

    idx = int(doc.get("index", -1))
    print("\n  选中候选 #%d：%s" % (idx, payload["options"][idx]))
    print("  候选 logits: %s" % [round(x, 3) for x in doc.get("logits", [])])
    print("  token 数: %s" % doc.get("n_tokens"))
    print("\n结论：模型可正常推理，游戏内会显示「本地 ONNX 决策模型」。")
    return 0


if __name__ == "__main__":
    sys.exit(main())
