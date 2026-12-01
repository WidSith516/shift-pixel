"""Rebuild the Windows package for the SHIFT prototype.

Produces deliverables/SHIFT_Windows_v0.4/ containing:
  SHIFT.exe   - official Godot 4.7.2 Windows editor binary (unmodified) with the
                packed game next to it (SHIFT.pck), i.e. the same runtime the
                previous v0.3 package used.
  SHIFT.pck   - export of the prototype with project.godot excluded, plus
                project.binary (ECFG) generated without an editor import step.
  build_manifest.json - hashes, file count and the smoke results.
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
SOURCE_OLD = ROOT / "deliverables" / "SHIFT_Windows_v0.3"
OUT = ROOT / "deliverables" / "SHIFT_Windows_v0.4"
LOGS = ROOT / "deliverables" / "log_phase2"


def run_godot(args: list[str], timeout: int = 900) -> subprocess.CompletedProcess:
    return subprocess.run(
        [str(GODOT), "--headless", "--path", str(PROJECT), *args],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=timeout,
    )


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def main() -> int:
    LOGS.mkdir(parents=True, exist_ok=True)
    OUT.mkdir(parents=True, exist_ok=True)

    # 1. ECFG project settings (no editor import needed).
    result = run_godot(["--script", "res://tests/emit_project_binary.gd"])
    (LOGS / "emit_project_binary.log").write_text(result.stdout + result.stderr, encoding="utf-8")
    match = re.search(r"PROJECT_ECFG ([A-Za-z0-9+/=]+)", result.stdout)
    if not match:
        print("project ECFG emit failed")
        print(result.stdout[-2000:])
        return 1
    project_binary = base64.b64decode(match.group(1))
    (PROJECT / "project.binary").write_bytes(project_binary)

    # 2. PCK export (project.godot is excluded so the binary settings are used).
    # Godot derives the output path relative to project.godot for longer
    # filenames, so the pack is written to a short name and renamed afterwards.
    stub = PROJECT / "phase2.pck"
    stub.unlink(missing_ok=True)
    result = run_godot(["--headless", "--path", str(PROJECT), "--export-pack", "Windows Desktop", "phase2.pck"])
    (LOGS / "export_pack.log").write_text(result.stdout + result.stderr, encoding="utf-8")
    candidates = [stub, PROJECT / ".phase2.pck"]
    produced = next((path for path in candidates if path.exists() and path.stat().st_size > 0), None)
    if produced is None:
        print("export-pack failed")
        print(result.stdout[-3000:])
        print(result.stderr[-3000:])
        return 1
    pck = OUT / "SHIFT.pck"
    pck.unlink(missing_ok=True)
    shutil.move(str(produced), str(pck))

    # 3. Runtime executable (official template-equivalent editor binary).
    exe = OUT / "SHIFT.exe"
    shutil.copyfile(SOURCE_OLD / "SHIFT.exe", exe)

    # 4. Smoke the packaged build in test mode.
    smoke_log = LOGS / "packaged_smoke_v3.log"
    smoke = subprocess.run(
        [str(exe), "--headless", "--", "--smoke-v3"],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=600,
        cwd=str(OUT),
    )
    smoke_log.write_text(smoke.stdout + smoke.stderr, encoding="utf-8")
    summary = re.search(r"SMOKE[_A-Z0-9]*SUMMARY.*", smoke.stdout)
    pck_files = len(re.findall(r"[^\\/]+\.(gd|tscn|tres|json|png|import|svg|ttf|csv|md|cfg)", result.stdout))
    manifest = {
        "pack_format": "Godot PCK v2 unencrypted",
        "runtime": "official 4.7.2 Windows binary (unmodified, same runtime as v0.3 package)",
        "pck_bytes": pck.stat().st_size,
        "exe_sha256": sha256(exe),
        "pck_sha256": sha256(pck),
        "project_binary_sha256": hashlib.sha256(project_binary).hexdigest(),
        "project_binary_bytes": len(project_binary),
        "smoke_exit": smoke.returncode,
        "smoke_summary": summary.group(0).strip() if summary else "see log_phase2/packaged_smoke_v3.log",
    }
    (OUT / "build_manifest.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    print(json.dumps(manifest, indent=2, ensure_ascii=False))
    return 0 if smoke.returncode == 0 else 2


if __name__ == "__main__":
    sys.exit(main())