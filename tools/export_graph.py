"""Export the Godot room graph generator output to a Lua-friendly JSON file.

Runs the Godot generator through a headless SceneTree script, then extracts the
compact manifest marker so the Maker/UrhoX project can consume the same
room/door/corridor/stair/obstacle data that the geometry validator checked.
"""
from __future__ import annotations

import base64
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(r"D:\shift-pixel")
GODOT = Path(r"D:\saint_ruin\tools\godot\godot_console.exe")
PROJECT = ROOT / "prototype"
OUT = ROOT / "maker_project" / "shift_habitat" / "assets" / "data" / "room_graph.json"

SEED = sys.argv[1] if len(sys.argv) > 1 else "20261108"


def export_full_manifest() -> dict:
    script = PROJECT / "tests" / "export_manifest_probe.gd"
    script.write_text(
        "extends SceneTree\n"
        "const GENERATOR=preload(\"res://room_graph_generator.gd\")\n"
        "func _initialize() -> void:\n"
        "\tvar seed=int(OS.get_environment(\"SHIFT_SEED\"))\n"
        "\tvar manifest=GENERATOR.new().generate_versioned(seed)\n"
        "\tprint(\"SHIFT_MANIFEST_B64 \"+Marshalls.raw_to_base64(GENERATOR.new().canonical_json(manifest).to_utf8_buffer()))\n"
        "\tquit(0)\n",
        encoding="utf-8",
    )
    import os
    env = dict(os.environ, SHIFT_SEED=SEED)
    result = subprocess.run(
        [str(GODOT), "--headless", "--path", str(PROJECT), "--script", "res://tests/export_manifest_probe.gd"],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        env=env,
        timeout=180,
    )
    match = re.search(r"SHIFT_MANIFEST_B64 ([A-Za-z0-9+/=]+)", result.stdout)
    if not match:
        raise SystemExit("manifest export failed:\n" + result.stdout[-2000:] + "\n" + result.stderr[-2000:])
    raw = base64.b64decode(match.group(1))
    return json.loads(raw.decode("utf-8"))


def main() -> None:
    manifest = export_full_manifest()
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(manifest, ensure_ascii=False, indent=1), encoding="utf-8")
    summary = {
        "seed": manifest.get("seed_text"),
        "schema": manifest.get("schema"),
        "rooms": len(manifest.get("rooms", [])),
        "major": manifest.get("major_room_count"),
        "doors": len(manifest.get("doors", [])),
        "corridors": len(manifest.get("corridors", [])),
        "stairs": len(manifest.get("stairs", [])),
        "obstacles": len(manifest.get("obstacles", [])),
        "valid": manifest.get("valid"),
        "diagnostics": manifest.get("validation", manifest.get("diagnostics", [])),
    }
    print(json.dumps(summary, ensure_ascii=False))


if __name__ == "__main__":
    main()