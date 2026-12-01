"""运行 activation_zone_probe，把激活区审计结果写成 data/psyche/activation_zones.json。"""
from __future__ import annotations

import json
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(r"D:\shift-pixel")
GODOT = pathlib.Path(r"D:\saint_ruin\tools\godot\godot_console.exe")
OUT = ROOT / "prototype" / "data" / "psyche" / "activation_zones.json"


def main() -> int:
    r = subprocess.run(
        [str(GODOT), "--headless", "--path", str(ROOT / "prototype"),
         "--script", "res://tests/activation_zone_probe.gd"],
        capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=300)
    text = (r.stdout or "") + "\n" + (r.stderr or "")
    m = re.search(r"AVZJSON (\{.*\})", text)
    if not m:
        print("AVZJSON not found in probe output")
        print(text[-800:])
        return 1
    data = json.loads(m.group(1))
    OUT.write_text(json.dumps(data, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"wrote {OUT}")
    print(f"activatable={len(data['activatable'])}/{data['defense_count']} "
          f"never={data['never_activated']} observed={len(data['observed_in_playthroughs'])}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
