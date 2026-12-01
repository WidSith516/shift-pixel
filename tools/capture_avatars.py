"""解码 avatar_render.gd 输出的 PAYLOAD，存成角色体素截图。

坑（踩过）：Godot 日志用 CRLF 折行，splitlines() 会把 base64 截断，
必须 replace("\\r\\n","\\n") 再 split("\\n")。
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
OUT = ROOT / "deliverables" / "screenshots_v0.4" / "avatars"


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.glob("*.png"):
        old.unlink()

    r = subprocess.run(
        [str(GODOT), "--path", str(ROOT / "prototype"), "--resolution", "1600x1000",
         "--script", "res://tests/avatar_render.gd"],
        capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=300,
    )
    text = ((r.stdout or "") + "\n" + (r.stderr or "")).replace("\r\n", "\n")

    names = {}
    for line in text.split("\n"):
        m = re.match(r"AVATAR (avatar_\d+) (\d+) bytes (.*)$", line.strip())
        if m:
            names[m.group(1)] = {"bytes": int(m.group(2)), "name": m.group(3).strip()}

    saved = []
    for line in text.split("\n"):
        if not line.startswith("PAYLOAD "):
            continue
        parts = line.split(" ", 2)
        if len(parts) < 3:
            continue
        key, b64 = parts[1], parts[2]
        try:
            raw = base64.b64decode(b64)
        except Exception:
            continue
        path = OUT / f"{key}.png"
        path.write_bytes(raw)
        info = names.get(key, {})
        saved.append({"file": path.name, "bytes": len(raw), "resident": info.get("name", "")})
        print(f"saved {path.name} {len(raw)} bytes {info.get('name','')}")

    (OUT / "manifest.json").write_text(
        json.dumps({"generated_by": "tools/capture_avatars.py",
                    "renderer": "godot windowed 1600x1000",
                    "pipeline": "voxel_body (grid + surface cull + MultiMesh)",
                    "files": saved}, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8")
    print(f"total {len(saved)}; exit={r.returncode}")
    return 0 if saved else 1


if __name__ == "__main__":
    sys.exit(main())