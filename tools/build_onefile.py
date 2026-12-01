"""Build the single distributable archive.

Why a launcher at all: the user hit Godot's "Couldn't load project data at path
D:/Games" error, which happens when the exe cannot find SHIFT.pck next to itself
(most often because the archive was opened and the exe run from inside it, or the
extraction kept a wrapper folder). The launcher makes the contract explicit:

  * cd /d "%~dp0"                    run from the extracted folder, always
  * %EXE% --main-pack %PCK%          never guess where the pack is
  * a pre-flight check that names every missing piece
  * a writable TMP under the folder   so the sidecar can import its deps

Structure inside the zip is FLAT - the files land directly in the folder the user
extracts to, so SHIFT.exe and SHIFT.pck are always siblings.
"""
import io
import os
import sys
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WIN = os.path.join(ROOT, "deliverables", "SHIFT_Windows_v0.4")
DELIV = os.path.join(ROOT, "deliverables")
# 随包只带这一套对话权重（默认 1.5B）+ 分词与模板
CHAT_KEEP = [
    "qwen2.5-1.5b-instruct-q4_k_m.gguf",
    "tokenizer.json",
    "chat_template.jinja",
    "config.json",
]
OUT = os.path.join(DELIV, "SHIFT_全量包_v0.4.zip")

README = """SHIFT / 交接之后  v0.4
================================

怎么运行
--------------------------------
1. 把这个压缩包**完整解压**到一个文件夹（不要在压缩软件里直接双击运行）
2. 进入解压出的文件夹，双击「启动游戏.bat」
3. 首次启动会加载 323MB 的本地模型，需要几秒

为什么必须用启动器
--------------------------------
游戏本体是 exe + SHIFT.pck 两个文件，exe 必须能在**自己旁边**找到 pck。
启动器会显式把 pck 路径传给 exe，所以不受从哪个目录双击的影响。

目录说明
--------------------------------
SHIFT.exe              游戏本体
SHIFT.pck              游戏数据（必须与 exe 同级同目录）
runtime\\               随包 Python 3.12 + numpy / onnxruntime / tokenizers
                       没有它，NPC 会退回本地模板
models\\                laya.dyn.int8.onnx（322M 编码器的 int8 版）+ 分词器
tools\\                 onnx_sidecar.py（推理侧车）与 sequence_min.py
启动游戏.bat            启动器（含依赖自检）
说明-系统手册.html      系统说明与策划配置入口

有权重 / 没权重的差别
--------------------------------
有权重：台词候选由本地模型按 NPC 的目标、张力、诊断、防御、状态、关系打分排序，
        界面标注「本地 ONNX 决策模型 · logits 已排序」
没权重：按措辞哈希确定性抽取，界面标注「本地模板（未接入模型）」
两条路取句来自同一个台词池，差别在于"选哪一句"。

模型是候选打分器，不是文本生成器：
它读上下文和候选的 [MASK] 位置，输出每个候选一个 logit。
所以台词池的质量直接决定观感。

已知缺口
--------------------------------
- 台词池当前 46 句（8 簇 × 5 手段 × 4 情绪档的扩充版在写）
- 异常收集品的确认弹窗未接界面
- 配方手动执行入口未做
"""


def add_tree(z, src_dir, arc_prefix, skip_ext=(".pyc",), only=None):
    """only: 只收这些相对路径（大小写不敏感）。None = 全收。"""
    n = 0
    allow = {x.lower() for x in only} if only else None
    for root, dirs, files in os.walk(src_dir):
        dirs[:] = [d for d in dirs if d != "__pycache__"]
        for fn in files:
            if fn.endswith(skip_ext):
                continue
            src = os.path.join(root, fn)
            rel = os.path.relpath(src, src_dir).replace("\\", "/")
            if allow is not None and rel.lower() not in allow:
                continue
            z.write(src, arc_prefix + "/" + rel)
            n += 1
    return n


def main():
    exe = os.path.join(WIN, "SHIFT.exe")
    pck = os.path.join(WIN, "SHIFT.pck")
    for p in (exe, pck):
        if not os.path.exists(p):
            print("missing:", p)
            return 1

    if os.path.exists(OUT):
        os.remove(OUT)

    print("building", os.path.relpath(OUT, ROOT))
    with zipfile.ZipFile(OUT, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as z:
        z.write(exe, "SHIFT.exe")
        z.write(pck, "SHIFT.pck")
        print("  SHIFT.exe + SHIFT.pck")

        models = os.path.join(WIN, "models")
        if os.path.isdir(models):
            n = add_tree(z, models, "models")
            print("  models/  %d files" % n)

        # 对话模型与 llama.cpp 运行时（放在 runtime/llama 下，随包分发）
        # 只带选定的权重：本地目录里可能同时躺着 0.5B 与 1.5B 两套，
        # 全带上会让包体多 1.5GB，而运行期只用一个。
        chat = os.path.join(DELIV, "models_chat")
        if os.path.isdir(chat):
            n = add_tree(z, chat, "models_chat", only=CHAT_KEEP)
            print("  models_chat/ %d files (allowlist)" % n)
        llama = os.path.join(DELIV, "llama")
        if os.path.isdir(llama):
            n = add_tree(z, llama, "runtime/llama", skip_ext=(".zip",))
            print("  runtime/llama %d files" % n)

        rt = os.path.join(WIN, "runtime")
        if os.path.isdir(rt):
            n = add_tree(z, rt, "runtime")
            print("  runtime/ %d files" % n)

        tools_dir = os.path.join(WIN, "tools")
        os.makedirs(tools_dir, exist_ok=True)
        for fn in ("onnx_sidecar.py", "sequence_min.py", "selftest_onnx.py", "chat_sidecar.py"):
            src = os.path.join(ROOT, "tools", fn)
            if os.path.exists(src):
                z.write(src, "tools/" + fn)
        print("  tools/   sidecar + sequence")

        bat = os.path.join(DELIV, "launcher", "启动游戏.bat")
        if os.path.exists(bat):
            z.write(bat, "启动游戏.bat")
            print("  启动游戏.bat")

        diag = os.path.join(DELIV, "launcher", "诊断.bat")
        if os.path.exists(diag):
            z.write(diag, "诊断.bat")
            print("  诊断.bat")

        guide = os.path.join(DELIV, "SHIFT_design_guide.html")
        if os.path.exists(guide):
            z.write(guide, "说明-系统手册.html")
            print("  说明-系统手册.html")

        z.writestr("说明-必读.txt", README.encode("utf-8"))
        print("  说明-必读.txt")

    size = os.path.getsize(OUT) / 1024 / 1024
    print("\nwrote %s  %.1f MB" % (os.path.relpath(OUT, ROOT), size))

    # 回读校验：确认根目录是扁平的，且 exe 与 pck 同级
    with zipfile.ZipFile(OUT) as z:
        names = z.namelist()
        roots = sorted({n.split("/")[0] for n in names})
        print("\n== verify ==")
        print("  root entries:", ", ".join(roots[:8]),
              ("… +%d" % (len(roots) - 8)) if len(roots) > 8 else "")
        ok = "SHIFT.exe" in names and "SHIFT.pck" in names
        print("  exe and pck at root:", "ok" if ok else "MISSING")
        print("  launcher at root:", "ok" if "启动游戏.bat" in names else "MISSING")
        has_rt = any(n.startswith("runtime/") for n in names)
        has_m = any(n.startswith("models/laya.dyn") for n in names)
        print("  runtime:", "ok" if has_rt else "MISSING",
              "  model:", "ok" if has_m else "MISSING")
        print("  files:", len(names))
        if not (ok and has_rt and has_m):
            return 1
    print("verify: PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
