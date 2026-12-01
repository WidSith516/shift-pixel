"""Build the release zip: exe + pck + models + a manifest, then verify it.

Why a zip and not just the folder: the model weights must travel with the game
(646MB of training checkpoints, but only the int8 ONNX is a runtime artefact),
and a manifest lets the game's startup chain confirm what it is running with.

Layout inside SHIFT_release.zip:
    耗竭线.exe
    耗竭线.pck
    models/laya.int8.onnx
    models/MODELS.json          <- what shipped, with sizes + sha256
    release_manifest.json       <- build info + startup contract

The startup contract (what the game checks):
    1. 耗竭线.pck exists next to the exe
    2. models/MODELS.json parses
    3. every declared model file exists and matches its sha256 prefix
    4. if any step fails -> the game must still boot and degrade to local text
"""
import argparse
import hashlib
import json
import os
import shutil
import time
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DELIV = os.path.join(ROOT, "deliverables")
WIN = os.path.join(DELIV, "耗竭线_Windows_v0.2")
GAME_NAME = "耗竭线"
MODEL_SRC = os.path.join(ROOT, "research", "chinese-jev", "deploy")
AI_DOC_MD = os.path.join(DELIV, "SHIFT_双模型交付说明_v0.7.md")
AI_DOC_HTML = os.path.join(DELIV, "SHIFT_双模型与世界行为验收_v0.7.html")
AI_EVIDENCE_JSON = os.path.join(DELIV, "SHIFT_双模型验收证据_v0.7.json")
# laya.dyn.int8.onnx 是 tools/patch_onnx_dynamic.py 修好静态 reshape 之后的产物，
# 实测 24–320 token 全通；旧的 laya.int8.onnx 只认 53 个 token，不能进包。
DEFAULT_MODELS = ["laya.dyn.int8.onnx"]


def sha256(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def build(models, out_zip, skip_models=False):
    exe = os.path.join(WIN, GAME_NAME + ".exe")
    pck = os.path.join(WIN, GAME_NAME + ".pck")
    for p in (exe, pck):
        if not os.path.exists(p):
            raise SystemExit("missing build artefact: %s (run rebuild_windows_package.py first)" % p)

    build_manifest_path = os.path.join(WIN, "build_manifest.json")
    with open(build_manifest_path, "r", encoding="utf-8") as f:
        build_manifest = json.load(f)
    if sha256(pck) != build_manifest.get("pck_sha256") or sha256(exe) != build_manifest.get("exe_sha256"):
        raise SystemExit("built exe or pck does not match build_manifest.json")
    if int(build_manifest.get("smoke_exit", -1)) != 0 or '"failures":[]' not in str(build_manifest.get("smoke_summary", "")).replace(" ", ""):
        raise SystemExit("built package has no passing recorded smoke test")

    for required in (os.path.join(WIN, "runtime", "python.exe"),
                     os.path.join(WIN, "models", "tokenizer", "tokenizer.json"),
                     os.path.join(ROOT, "tools", "onnx_sidecar.py"),
                     os.path.join(ROOT, "tools", "sequence_min.py")):
        if not os.path.isfile(required):
            raise SystemExit("missing inference dependency: %s" % required)
    entries = []          # (abs_path, arcname)
    entries.append((exe, GAME_NAME + ".exe"))
    entries.append((pck, GAME_NAME + ".pck"))

    model_meta = {}
    chat_meta = {}
    if not skip_models:
        for name in models:
            src = os.path.join(MODEL_SRC, name)
            if not os.path.exists(src):
                raise SystemExit("model not found: %s" % src)
            size = os.path.getsize(src)
            digest = sha256(src)
            model_meta[name] = {"bytes": size, "sha256": digest,
                                "runtime": "onnx-int8 (CPU)"}
            entries.append((src, "models/" + name))
            print("  + models/%s  %.1f MB" % (name, size / 1024 / 1024))

    # runtime：随包 python + numpy/onnxruntime/tokenizers，让玩家机器能本地跑模型
    win = WIN
    rt = os.path.join(win, "runtime")
    if os.path.isdir(rt) and not skip_models:
        n = 0
        for root, _dirs, files in os.walk(rt):
            for fn in files:
                src = os.path.join(root, fn)
                arc = "runtime/" + os.path.relpath(src, rt).replace("\\", "/")
                entries.append((src, arc))
                n += 1
        print("  + runtime/  %d files" % n)

    if not skip_models:
        chat_name = "qwen2.5-1.5b-instruct-q4_k_m.gguf"
        chat_src = os.path.join(DELIV, "models_chat", chat_name)
        chat_side = os.path.join(ROOT, "tools", "chat_sidecar.py")
        llama_dir = os.path.join(DELIV, "llama")
        for required in (chat_src, chat_side, os.path.join(llama_dir, "llama-cli.exe")):
            if not os.path.isfile(required):
                raise SystemExit("missing chat dependency: %s" % required)
        entries.append((chat_src, "models_chat/" + chat_name))
        chat_meta = {"path":"models_chat/" + chat_name, "bytes":os.path.getsize(chat_src), "sha256":sha256(chat_src), "role":"local_text_generation"}
        entries.append((chat_side, "tools/chat_sidecar.py"))
        for root, _dirs, files in os.walk(llama_dir):
            for fn in files:
                src = os.path.join(root, fn)
                entries.append((src, "runtime/llama/" + os.path.relpath(src, llama_dir).replace("\\", "/")))
        vulkan_dir = os.path.join(DELIV, "llama-vulkan")
        if os.path.isfile(os.path.join(vulkan_dir, "llama-cli.exe")):
            for root, _dirs, files in os.walk(vulkan_dir):
                for fn in files:
                    src = os.path.join(root, fn)
                    entries.append((src, "runtime/llama-vulkan/" + os.path.relpath(src, vulkan_dir).replace("\\", "/")))

    # 侧车与分词器：模型只有在这些旁边才能被调用
    for rel in ("tools/onnx_sidecar.py", "tools/sequence_min.py",
                "models/tokenizer/tokenizer.json"):
        src = os.path.join(ROOT, rel.replace("/", os.sep)) if rel.startswith("tools/") else os.path.join(win, rel.replace("/", os.sep))
        if os.path.exists(src):
            entries.append((src, rel))
            print("  + %s" % rel)

    for src, arc in ((os.path.join(ROOT, "research", "chinese-jev", "repo", "LICENSE"), "licenses/chinese-jev-LICENSE"),
                     (os.path.join(ROOT, "research", "chinese-jev", "models", "CJ-Medical", "LICENSE.txt"), "licenses/CJ-Medical-LICENSE.txt")):
        if not os.path.isfile(src):
            raise SystemExit("missing source license: %s" % src)
        entries.append((src, arc))

    for src, arc in (
        (AI_DOC_MD, "docs/AI_NATIVE_BASE.md"),
        (AI_DOC_HTML, "docs/ai_native_playbook.html"),
        (AI_EVIDENCE_JSON, "docs/AI_NATIVE_RUNTIME_EVIDENCE.json"),
        (os.path.join(DELIV, "AI_WORLD_CHANGE_EVIDENCE_v0.6.json"), "docs/AI_WORLD_CHANGE_EVIDENCE.json"),
        (os.path.join(DELIV, "SHIFT_v1.1_实机与双模型验收.html"), "docs/SHIFT_v1.1_实机与双模型验收.html"),
        (os.path.join(DELIV, "SHIFT_v1.1_review_render.png"), "docs/SHIFT_v1.1_review_render.png"),
        (os.path.join(DELIV, "SHIFT_dual_native_v1.1_包外验收记录.md"), "docs/SHIFT_dual_native_v1.1_包外验收记录.md"),
        (os.path.join(DELIV, "SHIFT_dual_native_v1.2_最终验收记录.md"), "docs/SHIFT_dual_native_v1.2_最终验收记录.md"),
        (os.path.join(DELIV, "SHIFT_dual_native_v1.3_最终验收记录.md"), "docs/SHIFT_dual_native_v1.3_最终验收记录.md"),
    ):
        if not os.path.exists(src):
            raise SystemExit("AI native document not found: %s" % src)
        entries.append((src, arc))
        print("  + %s" % arc)

    mod_json = {"schema": 1, "models": model_meta}
    tmp_dir = os.path.join(DELIV, "_release_tmp")
    os.makedirs(tmp_dir, exist_ok=True)
    mod_path = os.path.join(tmp_dir, "MODELS.json")
    with open(mod_path, "w", encoding="utf-8") as f:
        json.dump(mod_json, f, ensure_ascii=False, indent=2)
    entries.append((mod_path, "models/MODELS.json"))

    manifest = {
        "schema": 1,
        "product": GAME_NAME,
        "built_at": time.strftime("%Y-%m-%dT%H:%M:%S%z"),
        "contents": {"exe": GAME_NAME + ".exe", "pck": GAME_NAME + ".pck", "models": "models/", "docs": "docs/"},
        "ai_native": {
            "model": "models/laya.dyn.int8.onnx",
            "role": "legal_candidate_ranker",
            "authority": "rule_layer",
            "default_mode": "off",
            "bridge": "edge_ai_bridge.gd",
            "runtime": ["runtime/python.exe", "runtime/onnxruntime", "runtime/tokenizers"],
            "sidecar": "tools/onnx_sidecar.py",
            "docs": ["docs/AI_NATIVE_BASE.md", "docs/ai_native_playbook.html", "docs/AI_NATIVE_RUNTIME_EVIDENCE.json"]
        },
        "behavior_layers": {
            "type": "rules_and_data_in_pck",
            "files": ["decision_layer.gd", "ecology_runtime.gd", "npc_observation.gd", "relation_model.gd", "social_memory.gd"],
            "authority": "simulation_rules"
        },
        "game_build": {"pck_sha256":build_manifest["pck_sha256"], "exe_sha256":build_manifest["exe_sha256"], "smoke_exit":build_manifest["smoke_exit"]},
        "chat_model": chat_meta,
        "vulkan_runtime": {"version":"b12387", "source":"https://github.com/ggml-org/llama.cpp/releases/tag/b12387", "archive_sha256":"68462280e0801af67a5a02617cf155a0fa8018fd5f805b2285157b771c10da12"} if os.path.isfile(os.path.join(DELIV, "llama-vulkan", "llama-cli.exe")) else {},
        "chat_device_support": "Vulkan runtime bundled; detection and CPU fallback" if os.path.isfile(os.path.join(DELIV, "llama-vulkan", "llama-cli.exe")) else "CPU runtime only; Vulkan runtime not bundled",
        "startup_contract": [
            GAME_NAME + ".pck next to the exe",
            "models/MODELS.json parses",
            "each declared model exists and matches sha256",
            "on any failure: boot anyway, degrade to local text",
        ],
        "models_declared": list(model_meta.keys()),
    }
    man_path = os.path.join(tmp_dir, "release_manifest.json")
    with open(man_path, "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=2)
    entries.append((man_path, "release_manifest.json"))

    if os.path.exists(out_zip):
        os.remove(out_zip)
    total = 0
    with zipfile.ZipFile(out_zip, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as z:
        for src, arc in entries:
            z.write(src, arc)
            total += os.path.getsize(src)
            print("  packed %-28s %8.1f MB" % (arc, os.path.getsize(src) / 1024 / 1024))

    print("\nzip: %s" % out_zip)
    print("raw total: %.1f MB   zip size: %.1f MB"
          % (total / 1024 / 1024, os.path.getsize(out_zip) / 1024 / 1024))
    return manifest


def verify(out_zip):
    """Read the zip back and check the startup contract."""
    print("\n== verify ==")
    ok = True
    with zipfile.ZipFile(out_zip) as z:
        names = set(z.namelist())
        for req in ("耗竭线.exe", "耗竭线.pck", "models/MODELS.json",
                    "release_manifest.json", "docs/AI_NATIVE_BASE.md",
                    "docs/ai_native_playbook.html",
                    "docs/AI_NATIVE_RUNTIME_EVIDENCE.json",
                    "docs/AI_WORLD_CHANGE_EVIDENCE.json",
                    "docs/SHIFT_v1.1_实机与双模型验收.html",
                    "docs/SHIFT_v1.1_review_render.png",
                    "docs/SHIFT_dual_native_v1.1_包外验收记录.md",
                     "docs/SHIFT_dual_native_v1.2_最终验收记录.md",
                     "docs/SHIFT_dual_native_v1.3_最终验收记录.md",
                     "docs/SHIFT_dual_native_v1.3_最终验收记录.md",
                    "tools/chat_sidecar.py", "runtime/llama/llama-cli.exe"):
            present = req in names
            print("  %-28s %s" % (req, "ok" if present else "MISSING"))
            ok = ok and present
        if "models/MODELS.json" in names:
            meta = json.loads(z.read("models/MODELS.json").decode("utf-8"))
            for name, info in (meta.get("models") or {}).items():
                arc = "models/" + name
                if arc not in names:
                    print("  %-28s MISSING (declared in MODELS.json)" % arc)
                    ok = False
                    continue
                data = z.read(arc)
                good = len(data) == int(info["bytes"]) and \
                    hashlib.sha256(data).hexdigest() == info["sha256"]
                print("  %-28s %s (%d bytes)" % (arc, "ok" if good else "MISMATCH", len(data)))
                ok = ok and good
        if "release_manifest.json" in names:
            release = json.loads(z.read("release_manifest.json").decode("utf-8"))
            game = release.get("game_build") or {}
            pck_ok = "耗竭线.pck" in names and hashlib.sha256(z.read("耗竭线.pck")).hexdigest() == game.get("pck_sha256")
            exe_ok = "耗竭线.exe" in names and hashlib.sha256(z.read("耗竭线.exe")).hexdigest() == game.get("exe_sha256")
            print("  %-28s %s" % ("game build hashes", "ok" if pck_ok and exe_ok else "MISMATCH"))
            ok = ok and pck_ok and exe_ok
            chat = release.get("chat_model") or {}
            chat_path = str(chat.get("path", ""))
            chat_ok = bool(chat_path and chat_path in names)
            if chat_ok:
                digest = hashlib.sha256()
                size = 0
                with z.open(chat_path) as stream:
                    while True:
                        chunk = stream.read(1 << 20)
                        if not chunk:
                            break
                        digest.update(chunk)
                        size += len(chunk)
                chat_ok = size == int(chat.get("bytes", -1)) and digest.hexdigest() == chat.get("sha256")
            print("  %-28s %s" % ("Qwen weight hash", "ok" if chat_ok else "MISMATCH"))
            ok = ok and chat_ok
            if release.get("vulkan_runtime"):
                vulkan_ok = "runtime/llama-vulkan/llama-cli.exe" in names
                print("  %-28s %s" % ("Vulkan runtime", "ok" if vulkan_ok else "MISSING"))
                ok = ok and vulkan_ok
            ai = release.get("ai_native") or {}
            ai_ok = ai.get("model") == "models/laya.dyn.int8.onnx" \
                and ai.get("role") == "legal_candidate_ranker" \
                and ai.get("authority") == "rule_layer" \
                and ai.get("default_mode") == "off"
            print("  %-28s %s" % ("ai_native contract", "ok" if ai_ok else "MISMATCH"))
            ok = ok and ai_ok
    print("verify:", "PASS" if ok else "FAIL")
    return ok


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(DELIV, "耗竭线_全量体验包.zip"))
    ap.add_argument("--models", nargs="*", default=DEFAULT_MODELS)
    ap.add_argument("--skip-models", action="store_true")
    ap.add_argument("--no-verify", action="store_true")
    a = ap.parse_args()
    print("== build release zip ==")
    build(a.models, a.out, a.skip_models)
    if not a.no_verify:
        return 0 if verify(a.out) else 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
