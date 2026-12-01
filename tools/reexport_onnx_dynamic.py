"""Re-export the laya decision model with truly dynamic sequence length.

Why: the shipped deploy/laya.onnx and laya.int8.onnx accept EXACTLY 53 tokens.
probe_export.py already passes dynamic_axes, but the traced graph still contains
a constant inside /m/layers.0/self_attn/Reshape_4 -> the legacy tracer baked the
example length. A real session context is ~106 tokens, so the shipped artefacts
cannot serve the game.

This script re-exports with the TorchDynamo exporter (which records real dynamic
shapes) and then PROVES the result at several lengths, including parity against
the PyTorch model. It writes laya.dyn.onnx / laya.dyn.int8.onnx so the original
files are left untouched.

Usage:
    research/chinese-jev/.venv-laya/Scripts/python.exe tools/reexport_onnx_dynamic.py
"""
import os
import sys

import numpy as np
import torch

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BUNDLE = os.path.join(ROOT, "research", "chinese-jev", "models", "CJ-Medical")
OUT = os.path.join(ROOT, "research", "chinese-jev", "deploy")
REPO_SRC = os.path.join(ROOT, "research", "chinese-jev", "repo", "src")
if REPO_SRC not in sys.path:
    sys.path.insert(0, REPO_SRC)

FP32 = os.path.join(OUT, "laya.dyn.onnx")
INT8 = os.path.join(OUT, "laya.dyn.int8.onnx")


class Wrapper(torch.nn.Module):
    def __init__(self, m):
        super().__init__()
        self.m = m

    def forward(self, input_ids, attention_mask, marker_pos, marker_mask, qtype):
        return self.m(input_ids, attention_mask, marker_pos, marker_mask, qtype)


def build_sample(agent, n_pad):
    """One example: a real question, then pad/trim the token ids to n_pad."""
    q = {"type": "choice", "instructions": "选择行动。",
         "criteria": {"A": "去工作", "B": "休息", "C": "帮助同伴", "D": "回避"}}
    state = "居民体力 18，工时缺口 4，本班剩余时段 夜间。"
    items = agent._encode_state(state, ["a"], {"a": agent._to_internal(q)})
    from laya.common import collate_items
    b = collate_items([items], agent.tok.pad_token_id)
    ids = b["input_ids"]
    if ids.shape[1] < n_pad:
        pad = torch.full((1, n_pad - ids.shape[1]), int(agent.tok.pad_token_id),
                         dtype=ids.dtype)
        ids = torch.cat([ids, pad], dim=1)
        att = torch.cat([b["attention_mask"],
                         torch.zeros((1, n_pad - b["attention_mask"].shape[1]),
                                     dtype=b["attention_mask"].dtype)], dim=1)
    else:
        ids = ids[:, :n_pad]
        att = b["attention_mask"][:, :n_pad]
    return {"input_ids": ids, "attention_mask": att,
            "marker_pos": b["marker_pos"], "marker_mask": b["marker_mask"],
            "qtype": b["qtype"]}


def main():
    from laya import Agent
    agent = Agent(BUNDLE, device="cpu")
    model = agent.model.eval()
    wrapper = Wrapper(model).eval()

    # 单条样本即可；seq/options 的"动态"由 dynamic_shapes 显式声明（批内长度必须一致）
    one = build_sample(agent, 112)
    args = (one["input_ids"], one["attention_mask"], one["marker_pos"],
            one["marker_mask"], one["qtype"])
    from torch.export import Dim
    dB, dS, dO = Dim("batch"), Dim("seq"), Dim("options")
    dynamic_shapes = {
        "input_ids": {0: dB, 1: dS},
        "attention_mask": {0: dB, 1: dS},
        "marker_pos": {0: dB, 1: dO},
        "marker_mask": {0: dB, 1: dO},
        "qtype": {0: dB},
    }

    os.makedirs(OUT, exist_ok=True)
    torch.backends.mha.set_fastpath_enabled(False)
    print("exporting with dynamo=True ...")
    try:
        with torch.no_grad():
            torch.onnx.export(
                wrapper, args, FP32,
                input_names=["input_ids", "attention_mask", "marker_pos",
                             "marker_mask", "qtype"],
                output_names=["logits", "act"],
                dynamic_shapes=dynamic_shapes,
                opset_version=17,
                dynamo=True,
            )
        print("fp32 export OK %.1f MB" % (os.path.getsize(FP32) / 1e6))
    except Exception as exc:
        print("fp32 export FAILED: %s: %s" % (type(exc).__name__, str(exc)[:600]))
        return 1

    import onnxruntime as ort
    ok_all = True

    # 关键验证：多个长度必须都能跑（旧产物只有 53 能跑）
    print("\n== length sweep (fp32) ==")
    sess = ort.InferenceSession(FP32, providers=["CPUExecutionProvider"])
    for L in (24, 53, 106, 128, 200):
        s = build_sample(agent, L)
        feed = {k: s[k].numpy() for k in
                ("input_ids", "attention_mask", "marker_pos", "marker_mask", "qtype")}
        try:
            lg, ac = sess.run(None, feed)
            with torch.no_grad():
                tlg, tac = model(*[s[k] for k in
                                   ("input_ids", "attention_mask", "marker_pos",
                                    "marker_mask", "qtype")])
            d = float(np.abs(np.array(lg) - tlg.detach().numpy()).max())
            print("  L=%3d OK logits=%s  max|onnx-torch|=%.5f" % (L, np.array(lg).shape, d))
            if d > 1e-2:
                ok_all = False
        except Exception as exc:
            print("  L=%3d FAIL %s" % (L, str(exc)[:120]))
            ok_all = False

    try:
        from onnxruntime.quantization import QuantType, quantize_dynamic
        quantize_dynamic(FP32, INT8, weight_type=QuantType.QInt8)
        print("\nint8 quantize OK %.1f MB" % (os.path.getsize(INT8) / 1e6))
        print("== length sweep (int8) ==")
        sess8 = ort.InferenceSession(INT8, providers=["CPUExecutionProvider"])
        for L in (24, 106, 200):
            s = build_sample(agent, L)
            feed = {k: s[k].numpy() for k in
                    ("input_ids", "attention_mask", "marker_pos", "marker_mask", "qtype")}
            try:
                lg, _ = sess8.run(None, feed)
                print("  L=%3d OK logits=%s" % (L, np.array(lg).shape))
            except Exception as exc:
                print("  L=%3d FAIL %s" % (L, str(exc)[:120]))
                ok_all = False
    except Exception as exc:
        print("int8 quantize failed: %s" % str(exc)[:200])
        ok_all = False

    print("\nRESULT:", "PASS" if ok_all else "FAIL")
    return 0 if ok_all else 1


if __name__ == "__main__":
    raise SystemExit(main())
