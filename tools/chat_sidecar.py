"""Chat sidecar: run a GGUF chat model through llama.cpp and return one reply.

Why a separate process: llama.cpp is a native binary. The game cannot link it, so
it shells out - same pattern as the ONNX scorer sidecar.

Layout it expects (all relative to the extracted root, or to the repo when run in
development):

    tools/chat_sidecar.py      this file
    runtime/llama/llama-cli.exe
    models_chat/<any>.gguf
    models_chat/chat_template.jinja     (HakuChat only)

Input  (argv[1], base64 JSON):
    {system, user, task?, params?, max_tokens?, temp?, top_p?, top_k?, min_p?,
     repeat_penalty?, seed?, n_samples?, model?, template?, stop?}
Output (stdout, JSON):
    {ok, text, texts, ms, params, dropped[], source} or {ok:false, reason}

Sampling parameters, three layers (low wins):
    model profile (by weight name)  <-  task preset  <-  payload params/flat keys
Unknown keys pass through untouched. Flags the local llama-cli build does not
advertise in --help are dropped and reported in `dropped`, so the same sidecar
works with an old runtime (no --min-p) and a new one, and a rejected flag never
turns into "no reply".

Design notes:
  * --jinja + --chat-template-file so the model gets a real conversation, not a
    raw completion; without it the model echoed role prefixes back.
  * the prompt is passed as -p with -sys for the character sheet, so the weights
    never see our internal tag lines.
  * n_samples > 1 is supported for the parameter sweep: same prompt, different
    seeds. The game only reads `text`; experiments read `texts`.
  * failure is explicit. A missing binary or model must never look like a reply.
"""
import base64
import json
import os
import subprocess
import sys
import time

# 强制 UTF-8 输出：llama.cpp 的输出里可能含块字符，GBK 控制台会崩
try:
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
except Exception:
    pass

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)

CANDIDATES = [
    os.path.join(ROOT, "runtime", "llama-vulkan"),
    os.path.join(ROOT, "runtime", "llama"),
    os.path.join(ROOT, "deliverables", "llama-vulkan"),
    os.path.join(ROOT, "deliverables", "llama"),
]
MODEL_DIRS = [
    os.path.join(ROOT, "models_chat"),
    os.path.join(ROOT, "deliverables", "models_chat"),
]

# 默认 1.5B：0.5B 在实测里几乎写不出可用中文（可用率 4/24 vs 15/24）。
# 后两项是回退：老包里只有 0.5B 时仍然能跑。
MODEL_PREFERENCE = [
    "qwen2.5-1.5b-instruct-q4_k_m.gguf",
    "HakuChat-0.5B-CoT-Q8_0.gguf",
    "HakuChat-0.5B-CoT-Q4_K_M.gguf",
]

# ── 参数档案 ────────────────────────────────────────────────────────────────
# 与 prototype/data/dialogue/gen_params.json 同构。游戏内的那份负责"任务"层，
# 这里的这份负责"权重"层；两处都有内置兜底，所以丢文件也不会哑。
PARAM_DOC_PATHS = [
    os.path.join(ROOT, "models_chat", "gen_params.json"),
    os.path.join(ROOT, "data", "dialogue", "gen_params.json"),
    os.path.join(ROOT, "prototype", "data", "dialogue", "gen_params.json"),
    os.path.join(ROOT, "res", "data", "dialogue", "gen_params.json"),
]

DEFAULT_DOC = {
    "profiles": {
        "qwen2": {"temp": 0.72, "top_p": 0.85, "top_k": 30, "min_p": 0.05,
                  "repeat_penalty": 1.08, "max_tokens": 64},
        "haku": {"temp": 0.8, "top_p": 0.9, "top_k": 40, "min_p": 0.0,
                 "repeat_penalty": 1.12, "max_tokens": 48},
        "generic": {"temp": 0.8, "top_p": 0.9, "top_k": 40, "min_p": 0.0,
                    "repeat_penalty": 1.1, "max_tokens": 64},
    },
    "match": [["qwen", "qwen2"], ["hakuchat", "haku"], ["haku", "haku"],
              ["llama", "generic"], ["*", "generic"]],
    "tasks": {
        "talk": {"temp": 0.7, "max_tokens": 48, "seed": 0},
        "retry": {"temp": 0.55, "max_tokens": 48, "seed": 0},
        "event": {"temp": 0.45, "max_tokens": 40, "seed": 0},
        "sweep": {"temp": 0.7, "max_tokens": 48, "seed": 0},
    },
    "limits": {
        "temp": [0.0, 1.5], "top_p": [0.0, 1.0], "top_k": [-1, 200],
        "min_p": [0.0, 1.0], "repeat_penalty": [1.0, 2.0],
        "max_tokens": [8, 256], "seed": [-1, 2147483647],
    },
}

NUM_KEYS = ("temp", "top_p", "top_k", "min_p", "repeat_penalty", "max_tokens", "seed")


def _doc():
    for p in PARAM_DOC_PATHS:
        try:
            if os.path.exists(p):
                with open(p, "r", encoding="utf-8") as f:
                    d = json.load(f)
                if isinstance(d, dict) and d.get("profiles"):
                    return d
        except Exception:
            continue
    return DEFAULT_DOC


def _family(model):
    low = os.path.basename(model or "").lower()
    for needle, fam in _doc().get("match", DEFAULT_DOC["match"]):
        if needle == "*" or needle in low:
            return fam
    return "generic"


def _clamp(params):
    limits = _doc().get("limits", DEFAULT_DOC["limits"])
    out = dict(params)
    for k in NUM_KEYS:
        if k not in out:
            continue
        try:
            v = float(out[k])
        except (TypeError, ValueError):
            out.pop(k, None)
            continue
        lo, hi = limits.get(k, [None, None])
        if lo is not None:
            v = max(lo, min(hi, v))
        out[k] = int(round(v)) if k in ("top_k", "max_tokens", "seed") else v
    return out


def resolve_params(model, payload):
    """三层合成：权重档案 ← 任务预设 ← 调用方传的 params / 扁平键。"""
    d = _doc()
    fam = _family(model)
    params = dict(d.get("profiles", {}).get(fam, DEFAULT_DOC["profiles"]["generic"]))
    task = str(payload.get("task", "") or "")
    if task:
        t = d.get("tasks", {}).get(task, {})
        if isinstance(t, dict):
            params.update(t)
    extra = payload.get("params")
    if isinstance(extra, dict):
        params.update(extra)
    for k in NUM_KEYS + ("n_samples",):
        if k in payload and payload[k] is not None:
            params[k] = payload[k]
    return _clamp(params)


# ── 运行时能力探测 ──────────────────────────────────────────────────────────
_FLAGS = {}


def _help_text(exe):
    key = exe
    if key in _FLAGS:
        return _FLAGS[key]
    txt = ""
    try:
        r = subprocess.run([exe, "--help"], capture_output=True, text=True,
                           timeout=30, encoding="utf-8", errors="replace")
        txt = (r.stdout or "") + (r.stderr or "")
    except Exception:
        txt = ""
    _FLAGS[key] = txt
    return txt


def _supports(exe, flag):
    """宽松判断：--help 里出现过这个开关就算支持。探测失败时按"支持"处理，
    因为真不支持的运行时会以 exit!=0 结束，我们会再退回核心参数重跑一次。"""
    txt = _help_text(exe)
    if not txt.strip():
        return True
    return flag in txt


def build_args(exe, model, user, system, tmpl, params, stop, seed):
    """把参数翻成命令行。返回 (args, dropped)。"""
    dropped = []
    args = [exe, "-m", model, "--jinja", "-p", user, "-st", "--no-warmup", "-t", "4"]
    n = int(params.get("max_tokens", 64))
    args += ["-n", str(n)]
    # 基础两项老版本也有，直接给
    args += ["--temp", str(float(params.get("temp", 0.8)))]
    optional = [
        ("top_p", "--top-p", lambda v: str(float(v))),
        ("top_k", "--top-k", lambda v: str(int(v))),
        ("min_p", "--min-p", lambda v: str(float(v))),
        ("repeat_penalty", "--repeat-penalty", lambda v: str(float(v))),
    ]
    for key, flag, fmt in optional:
        if key not in params:
            continue
        if not _supports(exe, flag):
            dropped.append(flag)
            continue
        # min_p=0 是"关掉"，不必下发给不认识 0 的旧版本
        if key == "min_p" and float(params.get(key, 0.0)) <= 0.001:
            continue
        args += [flag, fmt(params[key])]
    if seed is not None:
        if _supports(exe, "--seed"):
            args += ["--seed", str(int(seed))]
        else:
            dropped.append("--seed")
    for s in stop or []:
        if str(s) != "":
            args += ["-r", str(s)]
    if system:
        args += ["-sys", system]
    if tmpl:
        args += ["--chat-template-file", tmpl]
    return args, dropped


def _device_listing(exe):
    try:
        r = subprocess.run([exe, "--list-devices"], capture_output=True, text=True,
                           timeout=15, encoding="utf-8", errors="replace")
        text = (r.stdout or "") + (r.stderr or "")
        lines = []
        in_devices = False
        for line in text.splitlines():
            if line.strip().lower().startswith("available devices"):
                in_devices = True
                continue
            item = line.strip()
            if in_devices and item and ":" in item and not item.lower().startswith(("error", "warning")):
                lines.append(item)
        return lines if r.returncode == 0 else []
    except Exception:
        return []


def _find_exe():
    for base in CANDIDATES:
        p = os.path.join(base, "llama-cli.exe")
        if os.path.exists(p):
            if "llama-vulkan" in base.lower() and not _device_listing(p):
                continue
            return p
    return ""


def _find_cpu_exe():
    for base in CANDIDATES:
        if "llama-vulkan" in base.lower():
            continue
        candidate = os.path.join(base, "llama-cli.exe")
        if os.path.isfile(candidate):
            return candidate
    return ""


def _find(paths):
    for base in MODEL_DIRS:
        p = os.path.join(base, paths)
        if os.path.exists(p):
            return p
    return ""


def _emit(doc):
    """Godot 的 OS.execute 按控制台代码页解码子进程输出，中文会被打坏。
    所以对外只写 ASCII：把 UTF-8 JSON 塞进 base64 信封。"""
    raw = json.dumps(doc, ensure_ascii=False).encode("utf-8")
    print(json.dumps({"b64": base64.b64encode(raw).decode("ascii")}))
    return 0


def fail(reason):
    return _emit({"ok": False, "reason": reason})


def main():
    if len(sys.argv) < 2:
        return fail("no payload")
    try:
        payload = json.loads(base64.b64decode(sys.argv[1]).decode("utf-8"))
    except Exception as exc:
        return fail("payload decode: %s" % exc)

    exe = _find_exe()
    model = ""
    # 允许显式指定权重（对比实验、以后换模型都用这条），找不到再走默认优先级。
    # 也可以用环境变量 SHIFT_CHAT_MODEL 指定，这样不重新打包也能换模型。
    explicit = str(payload.get("model", "") or os.environ.get("SHIFT_CHAT_MODEL", ""))
    if explicit and os.path.exists(explicit):
        model = explicit
    if not model:
        for cand in MODEL_PREFERENCE:
            model = _find(cand)
            if model:
                break
    # 模板：显式给了就用给的（空串=用权重里内嵌的 chat template）；
    # 没给才回退到模型目录里的 chat_template.jinja。
    # 对比别的模型时一定要传空串，否则会拿 HakuChat 的模板去套 Qwen，输出会漏出 <|user|> 这类角色标记。
    if "template" in payload:
        tmpl = str(payload.get("template") or "")
        if tmpl and not os.path.exists(tmpl):
            tmpl = ""
    else:
        tmpl = _find("chat_template.jinja")
        # 换到非 HakuChat 的权重时，目录里那个 jinja 是错的模板，
        # 套上去会漏出 <|system|> 这类角色标记：改用权重里内嵌的。
        if model and "HakuChat" not in os.path.basename(model):
            tmpl = ""
    if not exe:
        return fail("llama-cli.exe 缺失（runtime/llama 或 deliverables/llama）")
    if not model:
        return fail("模型缺失：%s" % " / ".join(MODEL_PREFERENCE))

    system = str(payload.get("system", ""))
    user = str(payload.get("user", ""))
    params = resolve_params(model, payload)
    stop = [str(s) for s in (payload.get("stop") or [])]
    k = max(1, min(4, int(params.get("n_samples", payload.get("n_samples", 1)) or 1)))
    base_seed = params.get("seed", None)
    if base_seed is not None:
        base_seed = int(base_seed)

    available_devices = _device_listing(exe)
    gpu_attempted = bool(available_devices) and _supports(exe, "--n-gpu-layers")
    gpu_fallback = False
    t0 = time.time()
    texts = []
    dropped_all = []
    degraded = False
    rc = -1
    for i in range(k):
        seed = None if base_seed is None else base_seed + i
        args, dropped = build_args(exe, model, user, system, tmpl, params, stop, seed)
        if gpu_attempted:
            args += ["--n-gpu-layers", "99"]
        dropped_all += [d for d in dropped if d not in dropped_all]
        try:
            r = subprocess.run(args, capture_output=True, text=True, timeout=180,
                               encoding="utf-8", errors="replace")
            if gpu_attempted and r.returncode != 0:
                cpu_exe = _find_cpu_exe() or exe
                cpu_args, _ = build_args(cpu_exe, model, user, system, tmpl, params, stop, seed)
                if _supports(cpu_exe, "--n-gpu-layers"):
                    cpu_args += ["--n-gpu-layers", "0"]
                r = subprocess.run(cpu_args, capture_output=True, text=True, timeout=180,
                                   encoding="utf-8", errors="replace")
                gpu_fallback = True
        except Exception as exc:
            if not gpu_attempted or not _find_cpu_exe():
                return fail("运行失败：%s" % exc)
            cpu_exe = _find_cpu_exe()
            cpu_args, _ = build_args(cpu_exe, model, user, system, tmpl, params, stop, seed)
            if _supports(cpu_exe, "--n-gpu-layers"):
                cpu_args += ["--n-gpu-layers", "0"]
            try:
                r = subprocess.run(cpu_args, capture_output=True, text=True, timeout=180,
                                   encoding="utf-8", errors="replace")
                gpu_fallback = True
            except Exception as cpu_exc:
                return fail("GPU 与 CPU 运行失败：%s / %s" % (exc, cpu_exc))
        # 兼容退路：某个可选开关不被接受时，去掉可选参数重跑一次，别把差异变成"没回话"
        if r.returncode != 0 and not degraded:
            low = ((r.stderr or "") + (r.stdout or "")).lower()
            if "invalid argument" in low or "unknown argument" in low or "error: " in low:
                core, _ = build_args(exe, model, user, system, tmpl,
                                     {"temp": params.get("temp", 0.8),
                                      "max_tokens": params.get("max_tokens", 64)},
                                     stop, None)
                try:
                    r = subprocess.run(core, capture_output=True, text=True, timeout=180,
                                       encoding="utf-8", errors="replace")
                    degraded = True
                    dropped_all.append("optional")
                except Exception:
                    pass
        got = _extract(r.stdout or "", user)
        rc = r.returncode
        if got:
            texts.append(got)
        if k == 1:
            break
    ms = int((time.time() - t0) * 1000)
    if not texts:
        return fail("无输出（exit %d）" % rc)
    return _emit({"ok": True, "text": texts[0], "texts": texts, "ms": ms,
                  "params": params, "dropped": dropped_all,
                  "degraded": degraded, "family": _family(model),
                  "available_devices": available_devices, "gpu_attempted": gpu_attempted,
                  "gpu_fallback": gpu_fallback, "model": os.path.basename(model)})


def _extract(stdout, prompt):
    """llama-cli 的输出里混着启动横幅与统计行；只取提示之后的回话。"""
    NOISE = ("Loading model", "build :", "model :", "ftype", "modalities",
             "using custom system prompt", "available commands", "/exit",
             "/regen", "/clear", "/help", "llama_", "system_info",
             "sampling", "generate:", "print_info", "load:", "clip:", "main:",
             "ggml_", "graph:", "warmup")
    lines = (stdout or "").splitlines()
    start = 0
    key = prompt.strip()
    if key:
        for idx, ln in enumerate(lines):
            if key in ln:
                start = idx + 1
                break
    keep = []
    for ln in lines[start:]:
        t = ln.strip()
        if not t:
            continue
        if t.startswith("[ Prompt:"):
            break
        if any(t.startswith(n) for n in NOISE):
            continue
        if t == ">" or t.startswith("> "):
            t = t[2:].strip() if len(t) > 2 else ""
            if not t:
                continue
        keep.append(t)
    text = " ".join(keep)
    for ch in ["\u2580", "\u2584", "\u2588", "\u2591", "\u2592", "\r"]:
        text = text.replace(ch, "")
    text = " ".join(text.split())
    return text.strip()

if __name__ == "__main__":
    raise SystemExit(main())
