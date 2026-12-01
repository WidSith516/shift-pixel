"""Decode PNG_BEGIN/PNG_END blocks printed by the Godot capture scripts."""
from __future__ import annotations

import base64
import re
import subprocess
import sys
from pathlib import Path

GODOT = Path(r"D:\saint_ruin\tools\godot\godot_console.exe")
PROJECT = Path(r"D:\shift-pixel\prototype")
OUT = Path(r"D:\shift-pixel\deliverables\screenshots_v0.4\godot")


def main() -> int:
    script = sys.argv[1] if len(sys.argv) > 1 else "res://tests/phase2_capture.gd"
    OUT.mkdir(parents=True, exist_ok=True)
    result = subprocess.run(
        [str(GODOT), "--headless", "--path", str(PROJECT), "--script", script],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=900,
    )
    log = Path(r"D:\shift-pixel\deliverables\log_phase2") / (Path(script).stem + ".log")
    log.parent.mkdir(parents=True, exist_ok=True)
    log.write_text(result.stdout + "\n---STDERR---\n" + result.stderr, encoding="utf-8")

    blocks = re.findall(r"PNG_BEGIN (\S+)\n([A-Za-z0-9+/=\n]+?)PNG_END", result.stdout, re.S)
    written = []
    for label, payload in blocks:
        data = base64.b64decode(payload.strip())
        path = OUT / f"{label}.png"
        path.write_bytes(data)
        written.append((label, len(data)))
    print(f"exit={result.returncode} frames={len(written)}")
    for label, size in written:
        print(f"  {label}.png {size} bytes")
    if "PHASE2_CAPTURE_COMPLETE" not in result.stdout:
        print(result.stdout[-1500:])
        print(result.stderr[-1500:])
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())