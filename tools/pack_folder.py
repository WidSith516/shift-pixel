"""把当前内容整包到一个文件夹（不是 zip）：双击即玩，且可整目录拷走。

和 build_onefile.py 的区别：那个出压缩包，这个出**目录**——
用户要在实机上直接试，解压这一步本身就是上次"找不到 pck"的来源之一。

纪律（与压缩包一致，不许放宽）：
  · SHIFT.exe 与 SHIFT.pck 必须同级同目录
  · 对话权重只带一套（默认 1.5B），否则包体多 1.5GB 而运行期只用一个
  · 启动器是 cp936 编码的 .bat，随包的是 tools/make_launcher.py 生成的版本
  · 打包后必须在**这个目录里**用 check 模式跑一次启动器，确认它认得所有文件

产物：
  deliverables/SHIFT_全量包_v0.5/            包目录
  deliverables/SHIFT_全量包_v0.5/打包清单.json
"""
import hashlib
import json
import os
import shutil
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DELIV = os.path.join(ROOT, "deliverables")
SRC = os.path.join(DELIV, "SHIFT_Windows_v0.4")
OUT = os.path.join(DELIV, "SHIFT_全量包_v0.5")

CHAT_KEEP = [
    "qwen2.5-1.5b-instruct-q4_k_m.gguf",
    "tokenizer.json",
    "chat_template.jinja",
    "config.json",
    "gen_params.json",
]
TOOLS_KEEP = ["onnx_sidecar.py", "sequence_min.py", "selftest_onnx.py",
              "chat_sidecar.py", "gen_params_sample.py"]

README = """SHIFT / 交接之后  v0.5
================================

怎么运行
--------------------------------
1. 整个文件夹拷到本机（不要在压缩软件里直接双击）
2. 双击「启动游戏.bat」
3. 首次启动要加载本地模型，约需数秒；之后每次对话 2–4 秒

出问题就双击「诊断.bat」，它会把缺失项与自检结果写进「诊断结果.txt」。

为什么必须用启动器
--------------------------------
游戏本体是 exe + SHIFT.pck 两个文件，exe 必须能在自己旁边找到 pck。
启动器显式传 --main-pack，所以从哪个目录双击都不影响。
启动器是 GBK 编码的批处理：中文乱码 = 编码被改成了 UTF-8，重新生成即可
（python tools/make_launcher.py）。

目录说明
--------------------------------
SHIFT.exe              游戏本体
SHIFT.pck              游戏数据（必须与 exe 同级）
runtime\\               随包 Python 3.12 + numpy / onnxruntime / tokenizers
runtime\\llama\\         llama.cpp（对话生成）
models\\                laya.dyn.int8.onnx（决策打分）+ 分词器
models_chat\\           qwen2.5-1.5b-instruct-q4_k_m.gguf（对话生成）
                        同目录的 gen_params.json 是采样参数档案
tools\\                 两个侧车：onnx_sidecar.py / chat_sidecar.py
启动游戏.bat            启动器（含依赖自检，加 check 参数只检查不启动）
诊断.bat                依赖诊断，结果写到 诊断结果.txt

两条模型链路各管什么
--------------------------------
决策模型（laya, ONNX）：从候选里挑一句。它不打字，只排序。
对话模型（qwen 1.5B）：真的写一句话。采样参数按"任务"给：
    对话 temp 0.70 / 事件 temp 0.45 / 重抽 temp 0.55
    权重档案再叠一层（qwen 用 top_p 0.85，HakuChat 用 0.90）
    运行时能力由侧车按 --help 探测，不支持的开关会被丢掉并记录
没有权重时：回话退回组装骨架，界面标注「组装骨架兜底：原因」。

回话怎么上屏
--------------------------------
等待点（他在斟酌…）→ 逐字 → 标点处停顿（逗号 0.10s / 句号 0.20s / 问号 0.22s）。
生成在子线程里跑，所以等待期间画面不冻。

已知缺口
--------------------------------
- 口癖命中率约 2/12：多数回话"正确但不带标记"
- 兜底骨架偶有串味（用了别人的记忆名词）
- 处境是否真的改变说话内容，尚未做同人对照
"""


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def copy_tree(src, dst, skip_ext=(".pyc", ".zip")):
    n = 0
    for root, dirs, files in os.walk(src):
        dirs[:] = [d for d in dirs if d != "__pycache__"]
        rel = os.path.relpath(root, src)
        tgt = dst if rel == "." else os.path.join(dst, rel)
        os.makedirs(tgt, exist_ok=True)
        for fn in files:
            if fn.endswith(skip_ext):
                continue
            shutil.copy2(os.path.join(root, fn), os.path.join(tgt, fn))
            n += 1
    return n


def main():
    if not os.path.isdir(SRC):
        print("missing source package:", SRC)
        return 1
    exe = os.path.join(SRC, "SHIFT.exe")
    pck = os.path.join(SRC, "SHIFT.pck")
    for p in (exe, pck):
        if not os.path.exists(p):
            print("missing:", p)
            return 1

    if os.path.isdir(OUT):
        print("cleaning", os.path.relpath(OUT, ROOT))
        shutil.rmtree(OUT)
    os.makedirs(OUT)

    t0 = time.time()
    shutil.copy2(exe, os.path.join(OUT, "SHIFT.exe"))
    shutil.copy2(pck, os.path.join(OUT, "SHIFT.pck"))
    print("  exe + pck")

    for name in ("runtime", "models", "tools"):
        src = os.path.join(SRC, name)
        if os.path.isdir(src):
            n = copy_tree(src, os.path.join(OUT, name))
            print("  %-8s %d files" % (name + "/", n))

    # 对话运行时与权重：从开发目录取，只带选定的那一套
    llama = os.path.join(DELIV, "llama")
    if os.path.isdir(llama):
        n = copy_tree(llama, os.path.join(OUT, "runtime", "llama"))
        print("  runtime/llama  %d files" % n)
    chat = os.path.join(DELIV, "models_chat")
    tgt = os.path.join(OUT, "models_chat")
    os.makedirs(tgt, exist_ok=True)
    kept = 0
    for fn in CHAT_KEEP:
        src = os.path.join(chat, fn)
        if os.path.exists(src):
            shutil.copy2(src, os.path.join(tgt, fn))
            kept += 1
    print("  models_chat    %d files (allowlist)" % kept)

    # 侧车：以仓库里的为准（比包里的新）
    tgt_tools = os.path.join(OUT, "tools")
    os.makedirs(tgt_tools, exist_ok=True)
    for fn in TOOLS_KEEP:
        src = os.path.join(ROOT, "tools", fn)
        if os.path.exists(src):
            shutil.copy2(src, os.path.join(tgt_tools, fn))
    print("  tools/        侧车已同步")

    for fn in ("启动游戏.bat", "诊断.bat"):
        src = os.path.join(DELIV, "launcher", fn)
        if os.path.exists(src):
            shutil.copy2(src, os.path.join(OUT, fn))
    print("  launcher")

    guide = os.path.join(DELIV, "SHIFT_design_guide.html")
    if os.path.exists(guide):
        shutil.copy2(guide, os.path.join(OUT, "说明-系统手册.html"))
    with open(os.path.join(OUT, "说明-必读.txt"), "w", encoding="utf-8", newline="\r\n") as f:
        f.write(README)
    print("  说明")

    # ── 校验 ──
    print("\n== verify ==")
    ok = True
    names = set(os.listdir(OUT))
    for need in ("SHIFT.exe", "SHIFT.pck", "启动游戏.bat", "诊断.bat"):
        if need not in names:
            print("  MISSING", need)
            ok = False
    gguf = [f for f in os.listdir(os.path.join(OUT, "models_chat"))
            if f.endswith(".gguf")]
    print("  chat weights:", ", ".join(gguf) or "none")
    if len(gguf) != 1:
        print("  FAIL: 对话权重必须恰好一套")
        ok = False
    raw = open(os.path.join(OUT, "启动游戏.bat"), "rb").read()
    try:
        raw.decode("cp936")
    except UnicodeDecodeError:
        print("  FAIL: 启动器不是合法 cp936（中文会乱码）")
        ok = False
    if b"--main-pack" not in raw:
        print("  FAIL: 启动器没有显式传 --main-pack")
        ok = False

    files = 0
    total = 0
    for root, dirs, fs in os.walk(OUT):
        dirs[:] = [d for d in dirs if d != "__pycache__"]
        for fn in fs:
            files += 1
            total += os.path.getsize(os.path.join(root, fn))
    print("  files: %d   size: %.1f MB" % (files, total / 1024 / 1024))

    # 真跑一次启动器（check 模式）：它认得文件才算打包成功
    log = os.path.join(OUT, "_check.txt")
    subprocess.run(["cmd", "/c", "启动游戏.bat check > _check.txt 2>&1"],
                   cwd=OUT, capture_output=True, text=True, timeout=300)
    txt = open(log, "rb").read().decode("cp936", "replace")
    os.remove(log)
    bad = [ln for ln in txt.splitlines() if "[X]" in ln or "[!]" in ln]
    print("  launcher check: %s" % ("OK" if not bad else "问题 " + str(bad)))
    if bad:
        ok = False

    manifest = {
        "built_at": time.strftime("%Y-%m-%d %H:%M:%S"),
        "root": os.path.relpath(OUT, ROOT),
        "files": files,
        "bytes": total,
        "exe_sha256": sha256(os.path.join(OUT, "SHIFT.exe")),
        "pck_sha256": sha256(os.path.join(OUT, "SHIFT.pck")),
        "chat_weights": gguf,
        "seconds": round(time.time() - t0, 1),
    }
    with open(os.path.join(OUT, "打包清单.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=2)
    print("\nwrote %s  (%.1f MB, %.0fs)" % (
        os.path.relpath(OUT, ROOT), total / 1024 / 1024, time.time() - t0))
    print("verify:", "PASS" if ok else "FAIL")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
