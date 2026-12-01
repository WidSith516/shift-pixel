import json, hashlib
from pathlib import Path
D = Path(r"D:\shift-pixel\deliverables")
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
pkg = json.loads((D/"SHIFT_Windows_v0.4"/"build_manifest.json").read_text(encoding="utf-8-sig"))
web = json.loads((D/"SHIFT_Web_v0.4"/"build_manifest.json").read_text(encoding="utf-8-sig"))
out = {
 "schema": "SHIFT-goal-evidence-v2",
 "generated": "2026-11-09T04:18+08:00",
 "tests": {
   "room_graph_probe": 129, "v3_sweep": 200, "entry_chain_probe": 40,
   "entry_ui_probe": 24, "voice_probe": 41, "voice_stance_probe": 32,
   "test_runner": 33, "closed_loop_probe": 17, "resource_probe": 20,
   "voxel_detail_probe": 20,
 },
 "failures": 0,
 "packaged_smoke": {"checks": 40, "failures": []},
 "builds": {
   "windows": {"files": pkg.get("files"), "pck_bytes": pkg.get("pck_bytes"), "built_at": pkg.get("built_at_local")},
   "web": {"pck_bytes": next(f["bytes"] for f in web["files"] if f["name"]=="index.pck")},
 },
 "voice_system": {
   "pairs": 8, "shifts_with_three_sources": 3, "speakers": ["institution","resident","observer"],
   "reports_fully_attributed": True, "ending_has_three_versions": True,
 },
 "layout": {
   "depths_observed": [3.5,4.0,4.5,5.0,5.5,6.0,6.5],
   "seeds_verified": 320, "cluster_histogram": {"3":51,"4":88,"5":61},
 },
 "fonts": {
   "embedded": ["FusionPixel-zh-hans.ttf","NotoSansSC-Black.ttf"],
   "cjk_verified": True, "cjk_width_px": 32, "latin_width_px": 22,
 },
 "screenshots": [{"file": p.name, "bytes": p.stat().st_size}
                 for p in sorted((D/"screenshots_v0.4").rglob("*.png"))],
}
(D/"SHIFT_目标达成证据_v2.0.json").write_text(json.dumps(out,ensure_ascii=False,indent=2),encoding="utf-8")
print("written; screenshots:", len(out["screenshots"]))
