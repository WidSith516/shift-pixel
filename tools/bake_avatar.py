"""Run the Godot baker and write the baked avatar part library to disk.

Godot runs headless and prints a base64 payload; this wrapper decodes it and
writes prototype/data/avatar/baked_parts.json (Godot itself cannot write files
inside the sandbox, FileAccess returns ERR 12).
"""

from __future__ import annotations

import base64
import json
import pathlib
import subprocess
import sys

GODOT = pathlib.Path(r"D:\saint_ruin\tools\godot\godot_console.exe")
ROOT = pathlib.Path(__file__).resolve().parents[1]
PROJECT = ROOT / "prototype"
OUT = PROJECT / "data" / "avatar" / "baked_parts.json"


def main() -> int:
    r = subprocess.run(
        [str(GODOT), "--headless", "--path", str(PROJECT),
         "--script", "res://tools/bake_avatar_parts.gd"],
        capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=300,
    )
    text = ((r.stdout or "") + "\n" + (r.stderr or "")).replace("\r\n", "\n")
    payload = None
    for line in text.split("\n"):
        if line.startswith("BAKE_PAYLOAD "):
            payload = line.split(" ", 1)[1].strip()
            break
    if payload is None:
        print("[bake] no payload; godot exit=", r.returncode)
        print(text[-1200:])
        return 1
    raw = base64.b64decode(payload).decode("utf-8")
    doc = json.loads(raw)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(doc, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"[bake] wrote {OUT} entries={doc.get('count')} bytes={OUT.stat().st_size}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
