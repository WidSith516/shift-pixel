"""The bake is not a Reshape initializer but a Constant [53] that gets Concat'd
into the reshape shape ([batch*seq, heads, head_dim]). Replace those constants
with -1 (reshape allows one inferred dim) so the graph is length-agnostic."""
import os
import sys

import numpy as np
import onnx
from onnx import numpy_helper

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "research", "chinese-jev", "deploy")
SRC = os.path.join(OUT, "laya.onnx")
DST = os.path.join(OUT, "laya.dyn.onnx")

if __name__ == "__main__":
    m = onnx.load(SRC)
    g = m.graph
    consts = {}
    for n in g.node:
        if n.op_type == "Constant":
            for a in n.attribute:
                if a.name == "value":
                    consts[n.output[0]] = (n, a, numpy_helper.to_array(a.t))

    # 哪些 Constant 被喂进 Concat，而该 Concat 又是某个 Reshape 的 shape
    reshape_shapes = set()
    for n in g.node:
        if n.op_type == "Reshape" and len(n.input) >= 2:
            reshape_shapes.add(n.input[1])
    concat_ok = set()
    for n in g.node:
        if n.op_type == "Concat" and len(n.output) > 0 and n.output[0] in reshape_shapes:
            for i in n.input:
                concat_ok.add(i)

    patched = []
    for name, (node, attr, arr) in consts.items():
        if name not in concat_ok:
            continue
        if arr.size != 1:
            continue
        if int(arr.reshape(-1)[0]) != 53:
            continue
        new = np.array([-1], dtype=arr.dtype)
        attr.t.CopyFrom(numpy_helper.from_array(new, attr.t.name))
        patched.append(node.name)

    print("patched %d constant(s)" % len(patched))
    for p in patched[:6]:
        print("   ", p)
    if not patched:
        print("nothing to patch")
        raise SystemExit(1)

    onnx.save(m, DST)
    print("wrote %s (%.1f MB)" % (DST, os.path.getsize(DST) / 1e6))

    REPO_SRC = os.path.join(ROOT, "research", "chinese-jev", "repo", "src")
    if REPO_SRC not in sys.path:
        sys.path.insert(0, REPO_SRC)
    import onnxruntime as ort
    from laya import Agent
    from laya.common import collate_items

    agent = Agent(os.path.join(ROOT, "research", "chinese-jev", "models", "CJ-Medical"),
                  device="cpu")

    def sample(n_pad):
        q = {"type": "choice", "instructions": "选择行动。",
             "criteria": {"A": "去工作", "B": "休息", "C": "帮助同伴", "D": "回避"}}
        state = "居民体力 18，工时缺口 4，本班剩余时段 夜间。"
        items = agent._encode_state(state, ["a"], {"a": agent._to_internal(q)})
        b = collate_items([items], agent.tok.pad_token_id)
        ids = b["input_ids"].numpy()
        att = b["attention_mask"].numpy()
        cur = ids.shape[1]
        if cur < n_pad:
            ids = np.concatenate([ids, np.full((1, n_pad - cur),
                                               int(agent.tok.pad_token_id),
                                               dtype=np.int64)], axis=1)
            att = np.concatenate([att, np.zeros((1, n_pad - cur), dtype=np.int64)], axis=1)
        else:
            ids, att = ids[:, :n_pad], att[:, :n_pad]
        mpos = b["marker_pos"].numpy().copy()
        mmask = b["marker_mask"].numpy().astype(bool)
        # 截断后 marker 可能越界：裁到有效范围，越界的候选标为无效
        over = mpos >= ids.shape[1]
        mpos[over] = ids.shape[1] - 1
        mmask[over] = False
        if not mmask.any():
            mmask[:, 0] = True
        return {"input_ids": ids, "attention_mask": att,
                "marker_pos": mpos, "marker_mask": mmask,
                "qtype": b["qtype"].numpy()}

    sess = ort.InferenceSession(DST, providers=["CPUExecutionProvider"])
    print("\n== length sweep ==")
    ok = True
    for L in (24, 53, 106, 128, 200, 320):
        try:
            lg, ac = sess.run(None, sample(L))
            print("  L=%3d OK logits=%s act=%s" % (L, np.array(lg).shape, np.array(ac).shape))
        except Exception as exc:
            print("  L=%3d FAIL %s" % (L, str(exc)[:110]))
            ok = False
    # int8 量化 + 同样扫描
    try:
        from onnxruntime.quantization import QuantType, quantize_dynamic
        qpath = os.path.join(OUT, "laya.dyn.int8.onnx")
        quantize_dynamic(DST, qpath, weight_type=QuantType.QInt8)
        print("\nint8 quantized: %.1f MB" % (os.path.getsize(qpath) / 1e6))
        sess8 = ort.InferenceSession(qpath, providers=["CPUExecutionProvider"])
        print("== length sweep (int8) ==")
        for L in (24, 53, 106, 200, 320):
            try:
                lg, _ = sess8.run(None, sample(L))
                print("  L=%3d OK logits=%s" % (L, np.array(lg).shape))
            except Exception as exc:
                print("  L=%3d FAIL %s" % (L, str(exc)[:110]))
                ok = False
    except Exception as exc:
        print("quantize failed: %s" % str(exc)[:160])
        ok = False

    print("\nRESULT:", "PASS" if ok else "FAIL")
    raise SystemExit(0 if ok else 1)
