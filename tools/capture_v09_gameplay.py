"""Capture actual extracted v0.9 gameplay and strict graphical smoke evidence."""
from pathlib import Path
import base64
import json
import os
import subprocess

ROOT = Path(r"D:\shift-pixel\deliverables\verify_release_dual_v0.9")
OUT = Path(r"D:\shift-pixel\deliverables\v0.9_graphical_smoke")
OUT.mkdir(parents=True, exist_ok=True)
save_dir = OUT / "acceptance_saves"
save_dir.mkdir(exist_ok=True)
env = os.environ.copy()
env["SHIFT_ACCEPTANCE_SAVE_DIR"] = str(save_dir)
proc = subprocess.run([str(ROOT / "SHIFT.exe"), "--", "--smoke-v3"],
                      cwd=ROOT, env=env, capture_output=True, encoding="utf-8",
                      errors="replace", timeout=600)
(OUT / "stdout.log").write_text(proc.stdout, encoding="utf-8")
(OUT / "stderr.log").write_text(proc.stderr, encoding="utf-8")
lines = proc.stdout.splitlines()
images = []
for i, line in enumerate(lines):
    if line.startswith("PNG_BEGIN ") and i + 2 < len(lines):
        name = line.removeprefix("PNG_BEGIN ").strip()
        if lines[i + 2].strip() != "PNG_END " + name:
            continue
        data = base64.b64decode(lines[i + 1], validate=True)
        (OUT / (name + ".png")).write_bytes(data)
        images.append({"name": name, "bytes": len(data)})
summary = next((x for x in lines if x.startswith("ACCEPT_V3_JSON ")), "")
result = {"exit": proc.returncode, "images": images, "acceptance": summary,
          "actual_extracted_executable": str(ROOT / "SHIFT.exe"),
          "save_directory": str(save_dir)}
(OUT / "capture_manifest.json").write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding="utf-8")
print(json.dumps(result, ensure_ascii=False))
raise SystemExit(0 if proc.returncode == 0 and len(images) >= 3 and '"failures":[]' in summary and '"check_count":40' in summary else 1)
