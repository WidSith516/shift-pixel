"""Build the phase-2 review package zip."""
from __future__ import annotations

import hashlib, json, zipfile
from pathlib import Path

ROOT = Path(r"D:\shift-pixel")
DELIV = ROOT / "deliverables"
OUT = DELIV / "SHIFT_第二阶段灰盒审阅包_v0.2.zip"

files = [
    DELIV / "SHIFT_第二阶段灰盒交付说明_v0.2.md",
    DELIV / "SHIFT_第二阶段PCG图数据契约_v0.2.json",
    DELIV / "SHIFT_第二阶段验收证据_v0.1.json",
    DELIV / "SHIFT_第二阶段实机验收清单_v0.1.md",
    DELIV / "SHIFT_Maker灰盒_验收记录.md",
    DELIV / "log_phase2" / "room_graph_probe.log",
    DELIV / "log_phase2" / "phase2_property_sweep.log",
    DELIV / "log_phase2" / "test_runner.log",
    DELIV / "log_phase2" / "graybox_ui_smoke.log",
    DELIV / "log_phase2" / "packaged_graybox_smoke.log",
    DELIV / "log_phase2" / "v03_package_smoke.log",
    DELIV / "log_phase2" / "phase2_capture_windowed.log",
    DELIV / "SHIFT_Windows_v0.4" / "build_manifest.json",
    DELIV / "SHIFT_Windows_v0.4" / "smoke_v3.log",
]
files += sorted((DELIV / "screenshots_v0.4" / "godot").glob("*.png"))
files += sorted((DELIV / "screenshots_v0.4").glob("web_*.png"))
files += sorted((DELIV / "screenshots_v0.4").glob("seed_inspector.png"))
files += [
    ROOT / "prototype" / "building_room_graph.gd",
    ROOT / "prototype" / "room_graph_generator.gd",
    ROOT / "prototype" / "room_graph_validator.gd",
    ROOT / "prototype" / "room_graph_graybox.gd",
    ROOT / "prototype" / "graybox_3d_view.gd",
    ROOT / "prototype" / "room_graph_graybox.tscn",
    ROOT / "prototype" / "room_graph_graybox_runner.tscn",
    ROOT / "prototype" / "tests" / "room_graph_probe.gd",
    ROOT / "prototype" / "tests" / "phase2_property_sweep.gd",
    ROOT / "prototype" / "tests" / "graybox_ui_smoke.gd",
    ROOT / "prototype" / "tests" / "phase2_capture.gd",
    ROOT / "prototype" / "README.md",
    ROOT / "tools" / "export_graph.py",
    ROOT / "tools" / "rebuild_windows_package.py",
    ROOT / "tools" / "gen" / "habitat.lua.txt",
    ROOT / "tools" / "gen" / "build_sources.js",
    ROOT / "tools" / "build_web_package.py",
    ROOT / "tools" / "build_seed_inspector.py",
    ROOT / "prototype" / "prototype_bootstrap.gd",
]

missing = [str(p) for p in files if not p.exists()]
if missing:
    raise SystemExit("missing files: " + "\n".join(missing))

manifest = []
with zipfile.ZipFile(OUT, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as z:
    for p in files:
        rel = p.relative_to(ROOT).as_posix()
        z.write(p, rel)
        manifest.append({"path": rel, "bytes": p.stat().st_size, "sha256": hashlib.sha256(p.read_bytes()).hexdigest()})
    z.writestr("MANIFEST.json", json.dumps({"schema": "SHIFT-phase2-review-package-v0.2", "files": manifest}, ensure_ascii=False, indent=2))
print(json.dumps({"zip": str(OUT), "files": len(manifest), "bytes": OUT.stat().st_size}, ensure_ascii=False))
