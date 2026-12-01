"""Rebuild the Windows package using the structural PCK writer (no editor import step)."""
from __future__ import annotations

import base64, hashlib, json, os, re, shutil, subprocess, sys
from pathlib import Path

ROOT = Path(r"D:\shift-pixel")
PROJECT = ROOT / "prototype"
GODOT = Path(r"D:\saint_ruin\tools\godot\godot_console.exe")
PACKAGE_NAME = "耗竭线"
SOURCE_OLD = ROOT / "deliverables" / "SHIFT_Windows_v0.3"
OUT = ROOT / "deliverables" / "耗竭线_Windows_v0.2"
LOGS = ROOT / "deliverables" / "log_phase2"
sys.path.insert(0, str(ROOT / "tools"))
import pack_pck


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def main() -> int:
    LOGS.mkdir(parents=True, exist_ok=True)
    OUT.mkdir(parents=True, exist_ok=True)

    result = subprocess.run([str(GODOT), "--headless", "--path", str(PROJECT), "--script", "res://tests/emit_project_binary.gd"],
                            capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=300)
    (LOGS / "emit_project_binary.log").write_text(result.stdout + result.stderr, encoding="utf-8")
    m = re.search(r"PROJECT_ECFG ([A-Za-z0-9+/=]+)", result.stdout)
    if not m:
        print("project ECFG emit failed"); print(result.stdout[-1500:]); return 1
    project_binary = base64.b64decode(m.group(1))
    (PROJECT / "project.binary").write_bytes(project_binary)

    pck = OUT / f"{PACKAGE_NAME}.pck"
    pck.unlink(missing_ok=True)
    info = pack_pck.build(pck)

    # Always re-copy so the file timestamp reflects THIS build, not the first one.
    exe = OUT / f"{PACKAGE_NAME}.exe"
    shutil.copyfile(SOURCE_OLD / "SHIFT.exe", exe)

    smoke_save_dir = LOGS / "acceptance_saves"
    smoke_save_dir.mkdir(parents=True, exist_ok=True)
    smoke_env = os.environ.copy()
    smoke_env["SHIFT_ACCEPTANCE_SAVE_DIR"] = str(smoke_save_dir)
    smoke = subprocess.run([str(exe), "--headless", "--", "--smoke-v3"], capture_output=True, text=True,
                           encoding="utf-8", errors="replace", timeout=600, cwd=str(OUT), env=smoke_env)
    (OUT / "smoke_v3.log").write_text(smoke.stdout, encoding="utf-8")
    (OUT / "smoke_v3_err.log").write_text(smoke.stderr, encoding="utf-8")
    summary = re.search(r"ACCEPT_V3_JSON .*", smoke.stdout)
    manifest = {
        "pack_format": "Godot PCK v2 unencrypted (structural writer, same layout as v0.3)",
        "runtime": "official 4.7.2 Windows editor binary (unmodified, same runtime as v0.3 package)",
        "files": info["files"],
        "pck_bytes": pck.stat().st_size,
        "exe_sha256": sha256(exe),
        "pck_sha256": sha256(pck),
        "project_binary_sha256": hashlib.sha256(project_binary).hexdigest(),
        "project_binary_bytes": len(project_binary),
        "built_at_local": __import__("datetime").datetime.now().astimezone().isoformat(timespec="seconds"),
        "smoke_exit": smoke.returncode,
        "smoke_summary": summary.group(0).strip() if summary else "see smoke_v3.log",
    }
    (OUT / "build_manifest.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    print(json.dumps(manifest, indent=2, ensure_ascii=False))
    return 0 if smoke.returncode == 0 else 2


if __name__ == "__main__":
    sys.exit(main())
