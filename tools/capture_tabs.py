"""跑 ui_tabs_render.gd（窗口渲染），解出 PAYLOAD 里的 base64 PNG，
存成 deliverables/screenshots_v0.4/tabs/ 下的证据图。

注意两点（都踩过）：
  1. Godot 日志会把超长 base64 按 CRLF 折行 —— 必须 replace("\\r\\n","\\n") 再 split，
     否则 splitlines() 会把 payload 截断。
  2. 中文页签名经子进程编码后不可靠 —— 文件名只用索引，标题单独写进 manifest.json。
"""
from __future__ import annotations

import base64
import json
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(r"D:\shift-pixel")
GODOT = pathlib.Path(r"D:\saint_ruin\tools\godot\godot_console.exe")
PROJECT = ROOT / "prototype"
OUT = ROOT / "deliverables" / "screenshots_v0.4" / "tabs"


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    # 清掉旧图（含编码损坏的文件名），避免证据目录里混着两种命名
    for old in OUT.glob("*.png"):
        old.unlink()

    result = subprocess.run(
        [str(GODOT), "--path", str(PROJECT), "--resolution", "1600x1000",
         "--script", "res://tests/ui_tabs_render.gd"],
        capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=300,
    )
    text = ((result.stdout or "") + "\n" + (result.stderr or "")).replace("\r\n", "\n")

    saved = []
    for line in text.split("\n"):
        if not line.startswith("PAYLOAD "):
            continue
        parts = line.split(" ", 2)
        if len(parts) < 3:
            continue
        name, b64 = parts[1], parts[2]
        try:
            raw = base64.b64decode(b64)
        except Exception:
            continue
        m = re.match(r"tab_(\d+)_", name)
        idx = m.group(1) if m else str(len(saved))
        path = OUT / f"tab_{idx}.png"
        path.write_bytes(raw)
        saved.append({"index": int(idx), "file": path.name, "bytes": len(raw)})
        print(f"saved {path.name} {len(raw)} bytes")

    titles = re.findall(r"UIRENDER tabs=(\d+)", text)
    manifest = {
        "generated_by": "tools/capture_tabs.py",
        "renderer": "godot windowed 1600x1000",
        "tab_count": int(titles[0]) if titles else len(saved),
        "note": "页签标题见运行日志；文件名只用索引以避免中文编码问题。",
        "files": sorted(saved, key=lambda x: x["index"]),
    }
    (OUT / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
                                       encoding="utf-8")
    print(f"total {len(saved)} screenshots; exit={result.returncode}")
    return 0 if saved else 1


if __name__ == "__main__":
    sys.exit(main())