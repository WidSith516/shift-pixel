"""Collect machine-readable evidence for the phase-2 review package."""
from __future__ import annotations

import hashlib, json, re, subprocess, sys
from pathlib import Path

ROOT = Path(r"D:\shift-pixel")
LOGS = ROOT / "deliverables" / "log_phase2"
DELIV = ROOT / "deliverables"
GODOT = Path(r"D:\saint_ruin\tools\godot\godot_console.exe")
PROJECT = ROOT / "prototype"


def decode_text(path: Path) -> str:
    b = path.read_bytes()
    if b.startswith((b"\xff\xfe", b"\xfe\xff")):
        return b.decode("utf-16", errors="replace")
    return b.decode("utf-8-sig", errors="replace")


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> int:
    probe = decode_text(LOGS / "room_graph_probe.log")
    prop = decode_text(LOGS / "phase2_property_sweep.log")
    tests = decode_text(LOGS / "test_runner.log")
    ui = decode_text(LOGS / "graybox_ui_smoke.log")
    pack = decode_text(LOGS / "packaged_graybox_smoke.log")
    v03 = decode_text(LOGS / "v03_package_smoke.log")
    pkg_manifest = json.loads((DELIV / "SHIFT_Windows_v0.4" / "build_manifest.json").read_text(encoding="utf-8-sig"))

    probe_summary = re.search(r"ROOM_GRAPH SUMMARY \| passes=(\d+) failures=(\d+)", probe)
    prop_json = re.search(r"PHASE2_PROPERTY_SWEEP_JSON (\{.*\})", prop)
    test_summary = re.search(r"TEST SUMMARY \| passes=(\d+) failures=(\d+)", tests)
    ui_json = re.search(r"GRAYBOX_UI_JSON (\{.*\})", ui)
    pack_json = re.search(r"GRAYBOX_ACCEPT_JSON (\{.*\})", pack)
    v03_json = re.search(r"ACCEPT_V3_JSON (\{.*\})", v03)

    result = {
        "schema": "SHIFT-phase2-evidence-v1",
        "generated_at": "2026-11-08T22:20+08:00",
        "contract": {
            "file": "deliverables/SHIFT_第二阶段PCG图数据契约_v0.2.json",
            "schema_id": "SHIFT-room-graph-v2",
            "generator_version": "room-graph-v2.1",
        },
        "room_graph_probe": {
            "passes": int(probe_summary.group(1)) if probe_summary else None,
            "failures": int(probe_summary.group(2)) if probe_summary else None,
            "log": "deliverables/log_phase2/room_graph_probe.log",
        },
        "property_sweep": json.loads(prop_json.group(1)) if prop_json else None,
        "property_sweep_log": "deliverables/log_phase2/phase2_property_sweep.log",
        "v03_regression": {
            "passes": int(test_summary.group(1)) if test_summary else None,
            "failures": int(test_summary.group(2)) if test_summary else None,
            "log": "deliverables/log_phase2/test_runner.log",
        },
        "graybox_ui_headless": json.loads(ui_json.group(1)) if ui_json else None,
        "packaged_graybox_smoke": json.loads(pack_json.group(1)) if pack_json else None,
        "packaged_v03_smoke": json.loads(v03_json.group(1)) if v03_json else None,
        "packages": {
            "v0.4": {
                "path": "deliverables/SHIFT_Windows_v0.4",
                "pck_sha256": pkg_manifest.get("pck_sha256"),
                "pck_bytes": pkg_manifest.get("pck_bytes"),
                "exe_sha256": pkg_manifest.get("exe_sha256"),
                "files": pkg_manifest.get("files"),
                "smoke_exit": pkg_manifest.get("smoke_exit"),
            },
            "v0.3_original": {
                "path": "deliverables/SHIFT_Windows_v0.3",
                "pck_sha256": sha256(DELIV / "SHIFT_Windows_v0.3" / "SHIFT.pck"),
                "pck_bytes": (DELIV / "SHIFT_Windows_v0.3" / "SHIFT.pck").stat().st_size,
                "exe_sha256": sha256(DELIV / "SHIFT_Windows_v0.3" / "SHIFT.exe"),
            },
        },
        "screenshots": [],
    }
    shot_dir = DELIV / "screenshots_v0.4" / "godot"
    for p in sorted(shot_dir.glob("*.png")):
        result["screenshots"].append({"file": str(p.relative_to(DELIV)).replace("\\", "/"), "bytes": p.stat().st_size, "sha256": sha256(p)})
    (DELIV / "SHIFT_第二阶段验收证据_v0.1.json").write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding="utf-8")
    print(json.dumps(result, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
