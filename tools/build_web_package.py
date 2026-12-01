"""Build a standalone HTML/Web build of the SHIFT prototype.

The installed editor is the .NET build, which cannot export to Web. The project
contains no C# code, so this script emulates Godot's Web export directly:

  1. emit project.binary (ECFG) exactly like the desktop package does
  2. pack the project into a Godot PCK v2 (structural writer, no editor import)
  3. copy the official 4.7.2 web_nothreads_release template
  4. fill the template's $GODOT_* placeholders into index.html

Output: deliverables/SHIFT_Web_v0.4/  (index.html + godot.js + index.wasm + index.pck)
"""
from __future__ import annotations

import base64
import hashlib
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(r"D:\shift-pixel")
PROJECT = ROOT / "prototype"
GODOT = Path(r"D:\saint_ruin\tools\godot\godot_console.exe")
TEMPLATE_ZIP = Path(r"C:\Users\admin\AppData\Roaming\Godot\export_templates\4.7.2.stable\web_nothreads_release.zip")
TMP = ROOT / ".tmp_web_template"
OUT = ROOT / "deliverables" / "SHIFT_Web_v0.4"
LOGS = ROOT / "deliverables" / "log_phase2"

sys.path.insert(0, str(ROOT / "tools"))
import pack_pck  # noqa: E402


def emit_project_binary() -> bytes:
    result = subprocess.run(
        [str(GODOT), "--headless", "--path", str(PROJECT), "--script", "res://tests/emit_project_binary.gd"],
        capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=300,
    )
    (LOGS / "web_emit_project_binary.log").write_text(result.stdout + result.stderr, encoding="utf-8")
    m = re.search(r"PROJECT_ECFG ([A-Za-z0-9+/=]+)", result.stdout)
    if not m:
        raise SystemExit("project ECFG emit failed:\n" + result.stdout[-1500:])
    return base64.b64decode(m.group(1))


def main() -> int:
    LOGS.mkdir(parents=True, exist_ok=True)
    OUT.mkdir(parents=True, exist_ok=True)

    # 1. project.binary
    project_binary = emit_project_binary()
    (PROJECT / "project.binary").write_bytes(project_binary)

    # 2. PCK
    pck = OUT / "index.pck"
    pck.unlink(missing_ok=True)
    info = pack_pck.build(pck)

    # 3. template
    if TMP.exists():
        shutil.rmtree(TMP)
    import zipfile
    with zipfile.ZipFile(TEMPLATE_ZIP) as z:
        z.extractall(TMP)
    shutil.copyfile(TMP / "godot.js", OUT / "godot.js")
    shutil.copyfile(TMP / "godot.wasm", OUT / "index.wasm")
    # worklet 的文件名必须与 executable 一致（这里是 index），
    # 否则浏览器会 404，音频初始化报 AbortError。
    for extra, target in (
        ("godot.audio.worklet.js", "index.audio.worklet.js"),
        ("godot.audio.position.worklet.js", "index.audio.position.worklet.js"),
    ):
        shutil.copyfile(TMP / extra, OUT / target)

    # 4. index.html
    template = (TMP / "godot.html").read_text(encoding="utf-8")
    config = {
        "args": ["--room-graph-graybox"] if "--graybox" in sys.argv else [],
        "canvasResizePolicy": 2,
        "executable": "index",
        "experimentalVK": False,
        "fileSizes": {
            "index.pck": pck.stat().st_size,
            "index.wasm": (OUT / "index.wasm").stat().st_size,
        },
        "focusCanvas": True,
        "gdextensionLibs": [],
        "mainPack": "index.pck",
    }
    html = template
    html = html.replace("$GODOT_PROJECT_NAME", "SHIFT · 交班之后 / 第二阶段灰盒")
    html = html.replace("$GODOT_SPLASH_COLOR", "#0b141a")
    html = html.replace("$GODOT_HEAD_INCLUDE", "")
    html = html.replace("$GODOT_SPLASH_CLASSES", "show-image--false fullsize--true use-filter--false")
    html = html.replace('src="$GODOT_SPLASH"', 'src="data:,"')
    html = html.replace("$GODOT_URL", "godot.js")
    html = html.replace("$GODOT_CONFIG", json.dumps(config))
    html = html.replace("$GODOT_THREADS_ENABLED", "false")
    mode_js = (
        "const __mode = new URLSearchParams(location.search).get('mode');\n"
        "if (__mode === 'graybox') { GODOT_CONFIG.args = ['--room-graph-graybox']; }\n"
        "document.title = (__mode === 'graybox' ? 'SHIFT · 双层PCG灰盒 / v3 分区组团' : 'SHIFT · 交班之后');\n"
        "const __lbl = document.getElementById('activelabel');\n"
        "if (__lbl) __lbl.textContent = (__mode === 'graybox' ? '当前：双层灰盒' : '当前：入局链');\n"
    )
    html = html.replace("const GODOT_THREADS_ENABLED = false;", "const GODOT_THREADS_ENABLED = false;\n" + mode_js)
    # 顶部导航必须每次构建都重新注入，否则会被模板覆盖掉。
    nav = (
        '<div id="topnav" style="position:fixed;top:0;left:0;right:0;z-index:99;'
        'background:rgba(11,20,26,.92);border-bottom:1px solid #3b565d;padding:6px 14px;'
        'font:13px sans-serif;color:#9bafad;display:flex;gap:18px;align-items:center">'
        '<b style="color:#a4c6a8">SHIFT</b>'
        '<a href="index.html" style="color:#7ec0c1;text-decoration:none">入局链</a>'
        '<a href="index.html?mode=graybox" style="color:#7ec0c1;text-decoration:none">双层灰盒</a>'
        '<a href="assets.html" style="color:#7ec0c1;text-decoration:none">体素资产</a>'
        '<a href="seed_inspector.html" style="color:#7ec0c1;text-decoration:none">Seed 检视器</a>'
        '<a href="design2/index.html" style="color:#d9b983;text-decoration:none">设计文档</a>'
        '<a href="design2/defenses.html" style="color:#d9b983;text-decoration:none">防御</a>'
        '<a href="guide.html" style="color:#d9b983;text-decoration:none">操作指引</a>'
        '<span id="activelabel" style="margin-left:auto;color:#e1e3d6"></span></div>'
        '<style>body{overflow:hidden}#canvas{position:fixed;top:32px!important;left:0;'
        'width:100%!important;height:calc(100% - 32px)!important}</style>'
    )
    html = html.replace("<body>", "<body>" + nav)
    # favicon：浏览器会自动请求，不提供会在控制台留一条无害的 404
    html = html.replace("</head>", '<link rel="icon" type="image/png" href="favicon.png"></head>')
    (OUT / "index.html").write_text(html, encoding="utf-8")

    manifest = {
        "target": "web (wasm, single-threaded, OpenGL compatibility)",
        "built_at_local": __import__("datetime").datetime.now().astimezone().isoformat(timespec="seconds"),
        "entry": "index.html",
        "serve_command": "python -m http.server 8000 --directory deliverables/SHIFT_Web_v0.4",
        "files": [],
        "template": str(TEMPLATE_ZIP.name),
        "pck_md5_verified": info,
        "project_binary_bytes": len(project_binary),
        "project_binary_sha256": hashlib.sha256(project_binary).hexdigest(),
    }
    for p in sorted(OUT.iterdir()):
        if p.is_file():
            digest = hashlib.sha256(p.read_bytes()).hexdigest()
            manifest["files"].append({"name": p.name, "bytes": p.stat().st_size, "sha256": digest})
    (OUT / "build_manifest.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    print(json.dumps(manifest, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())