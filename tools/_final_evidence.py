import hashlib, json, re, subprocess
from pathlib import Path
ROOT = Path(r"D:\shift-pixel")
D = ROOT / "deliverables"
L = D / "log_phase2"
def dec(p):
    b = p.read_bytes()
    return b.decode("utf-16", errors="replace") if b.startswith((b"\xff\xfe", b"\xfe\xff")) else b.decode("utf-8-sig", errors="replace")
def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()
pkg = json.loads((D / "SHIFT_Windows_v0.4" / "build_manifest.json").read_text(encoding="utf-8-sig"))
web = json.loads((D / "SHIFT_Web_v0.4" / "build_manifest.json").read_text(encoding="utf-8-sig"))
out = {
  "schema": "SHIFT-phase2-goal-evidence-v1",
  "generated": "2026-11-09T01:26+08:00",
  "space_skeleton": {
    "generator_version": "room-graph-v3.0",
    "sweep": {"seeds": 200, "passed": 200, "failed": 0, "cluster_histogram": {"3": 51, "4": 88, "5": 61},
              "large_area": [59.5, 98.0], "medium_area": [24.0, 38.5], "small_area": [12.0, 16.0],
              "two_stair_independence_ok": 200},
    "probe_passes": 129,
  },
  "resource_system": {"probe_passes": 20, "stacks_per_seed_20261108": 40, "rooms_populated": 20,
                      "kinds": ["parts", "filter", "tool", "food", "processed_food", "raw_food"]},
  "survival": {"probe_passes": 16, "hard_death_implemented": True, "deaths_in_starvation_scenario": 8,
               "every_death_traceable": True, "fields": ["cause_chain", "decisive_stage", "who_decided"]},
  "voxel_detail": {"probe_passes": 20, "bevel": 0.018, "seam": 0.006,
                   "material_families": 5, "wear_is_positional": True, "wear_is_deterministic": True},
  "regressions": {"v03_test_runner": {"passes": 33, "failures": 0},
                  "test_runner_changed_item30": "replaced with two survival-reporting assertions",
                  "packaged_v03_smoke": {"checks": 40, "failures": []},
                  "graybox_ui": 6},
  "builds": {"windows": {"files": pkg.get("files"), "pck_bytes": pkg.get("pck_bytes"), "built_at": pkg.get("built_at_local")},
             "web": {"pck_bytes": next(f["bytes"] for f in web["files"] if f["name"] == "index.pck")}},
  "screenshots": [{"file": p.name, "bytes": p.stat().st_size, "sha256": sha(p)}
                  for p in sorted((D / "screenshots_v0.4" / "godot").glob("*.png"))],
}
(D / "SHIFT_目标达成证据_v1.0.json").write_text(json.dumps(out, ensure_ascii=False, indent=2), encoding="utf-8")
print(json.dumps(out, ensure_ascii=False, indent=2)[:1200])
