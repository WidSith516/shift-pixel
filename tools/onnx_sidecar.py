"""ONNX sidecar: score candidate replies with the local laya model.

The model is a candidate scorer, not a generator
------------------------------------------------
research/chinese-jev is "typed decision models". laya is a 322M mmBERT encoder
exposed as a candidate-decision interface:

    input_ids, attention_mask      the sequence
    marker_pos  [batch, options]   one [MASK] position per candidate
    marker_mask [batch, options]   which candidates are real
    qtype       [batch]
      -> logits [batch, options]   one score per candidate
      -> act    [batch, 2]

So it can RANK candidate texts; it cannot write new ones. The game supplies the
candidates (session_assembly.options_for) and the text layer still exists.

Usage (called by inference_client.gd, which cannot write temp files):
    python onnx_sidecar.py <base64-json>

Payload:
    {"model_path", "tokenizer_dir", "instructions", "options": [...],
     "state": {...}, "qtype": 0}

Output (stdout, single JSON line):
    {"ok": true, "index": 2, "logits": [...], "act": [...], "n_options": 3}
    {"ok": false, "reason": "..."}
"""
import base64
import json
import os
import sys
import tempfile

# 被游戏进程（OS.execute）拉起时，继承的 TEMP 可能不可写，
# numpy/onnxruntime 导入会因此失败。先在脚本旁建一个可用临时目录。
def _ensure_tmp():
    here = os.path.dirname(os.path.abspath(__file__))
    cand = [os.path.join(here, "_tmp"), os.path.join(os.path.expanduser("~"), "_shift_tmp")]
    for d in cand:
        try:
            os.makedirs(d, exist_ok=True)
            probe = os.path.join(d, ".w")
            with open(probe, "w") as f:
                f.write("x")
            os.remove(probe)
            os.environ["TMP"] = d
            os.environ["TEMP"] = d
            os.environ["TMPDIR"] = d
            tempfile.tempdir = d
            return d
        except Exception:
            continue
    return None

_ensure_tmp()

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REPO_SRC = os.path.join(ROOT, "research", "chinese-jev", "repo", "src")



class _TokAdapter:
    """Minimal stand-in for a HF tokenizer, backed by tokenizers.Tokenizer."""

    def __init__(self, tok_dir):
        import json as _json
        import os as _os
        from tokenizers import Tokenizer
        path = _os.path.join(tok_dir, "tokenizer.json")
        if not _os.path.exists(path):
            raise RuntimeError("tokenizer.json missing in %s" % tok_dir)
        self._t = Tokenizer.from_file(path)
        self.cls_token_id = self._special("[CLS]")
        self.sep_token_id = self._special("[SEP]")
        self.mask_token_id = self._special("[MASK]")
        self.pad_token_id = self._special("[PAD]")
        self.mask_token = "[MASK]"

    def _special(self, text):
        tid = self._t.token_to_id(text)
        if tid is not None:
            return int(tid)
        return int(self._t.get_vocab_size() - 1)

    def __call__(self, text, add_special_tokens=False, truncation=False,
                 max_length=None):
        enc = self._t.encode(str(text), add_special_tokens=add_special_tokens)
        ids = list(enc.ids)
        if truncation and max_length:
            ids = ids[:int(max_length)]
        return {"input_ids": ids}


def fail(reason):
    print(json.dumps({"ok": False, "reason": reason}, ensure_ascii=False))
    return 1


def main():
    if len(sys.argv) < 2:
        return fail("no payload")
    try:
        payload = json.loads(base64.b64decode(sys.argv[1]).decode("utf-8"))
    except Exception as exc:
        return fail("payload decode: %s" % exc)

    model_path = payload.get("model_path", "")
    tok_dir = payload.get("tokenizer_dir", "")
    options = payload.get("options") or []
    if not model_path or not os.path.exists(model_path):
        return fail("model not found: %s" % model_path)
    if not tok_dir or not os.path.isdir(tok_dir):
        return fail("tokenizer not found: %s" % tok_dir)
    if len(options) < 2:
        return fail("need at least 2 options, got %d" % len(options))

    try:
        import numpy as np
        import onnxruntime as ort
        pass
    except Exception as exc:
        return fail("deps missing: %s" % exc)

    # 优先用研究仓库里的包；发布包里没有仓库，就退回与侧车同级的 vendored 单文件
    here = os.path.dirname(os.path.abspath(__file__))
    if here not in sys.path:
        sys.path.insert(0, here)
    try:
        from chinese_jev.sequence import build_sequence, normalize_question
    except Exception:
        try:
            from sequence_min import build_sequence, normalize_question
        except Exception as exc:
            return fail("sequence module missing: %s" % exc)

    try:
        tok = _TokAdapter(tok_dir)
        qdef = {"type": "choice",
                "instructions": payload.get("instructions", "pick the reply that fits"),
                "criteria": {str(o): None for o in options}}
        q = normalize_question(qdef)
        ids, markers = build_sequence(tok, payload.get("state") or {}, q)
    except Exception as exc:
        return fail("sequence build failed: %s" % exc)

    k = len(markers)
    if k != len(options):
        return fail("markers(%d) != options(%d): prompt budget collapsed" % (k, len(options)))

    feed = {
        "input_ids": np.array([ids], dtype=np.int64),
        "attention_mask": np.ones((1, len(ids)), dtype=np.int64),
        "marker_pos": np.array([markers], dtype=np.int64),
        "marker_mask": np.array([[True] * k], dtype=bool),
        "qtype": np.array([int(payload.get("qtype", 0))], dtype=np.int64),
    }
    available = ort.get_available_providers()
    preferred = next((p for p in ("CUDAExecutionProvider", "DmlExecutionProvider") if p in available), None)
    attempts = [[preferred, "CPUExecutionProvider"], ["CPUExecutionProvider"]] if preferred else [["CPUExecutionProvider"]]
    failures = []
    for providers in attempts:
        try:
            sess = ort.InferenceSession(model_path, providers=providers)
            logits, act = sess.run(None, feed)
            configured_providers = sess.get_providers()
            break
        except Exception as exc:
            failures.append(str(exc))
    else:
        return fail("inference failed: %s" % " | ".join(failures))

    scores = [float(x) for x in logits[0][:k]]
    print(json.dumps({
        "ok": True,
        "index": int(max(range(k), key=lambda i: scores[i])),
        "logits": scores,
        "act": [float(x) for x in act[0]],
        "n_options": k,
        "n_tokens": len(ids),
        "available_providers": available,
        "configured_providers": configured_providers,
        "fallback_errors": failures,
    }, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
