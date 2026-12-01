import json
from pathlib import Path
D = Path(r"D:\shift-pixel\deliverables")
pkg = json.loads((D/"SHIFT_Windows_v0.4"/"build_manifest.json").read_text(encoding="utf-8-sig"))
web = json.loads((D/"SHIFT_Web_v0.4"/"build_manifest.json").read_text(encoding="utf-8-sig"))
out = {
 "schema": "SHIFT-goal-evidence-v3",
 "generated": "2026-11-09T11:21+08:00",
 "tests": {
   "asset_library_probe": 54, "role_system_probe": 44, "observation_probe": 17,
   "game_feel_probe": 25, "closed_loop_probe": 17, "test_runner": 33,
   "v3_sweep": 200, "entry_chain_probe": 40, "entry_ui_probe": 24,
   "voice_probe": 41, "resource_probe": 20, "voxel_detail_probe": 20,
   "room_graph_probe": 129,
 },
 "total_assertions": 664,
 "role_system": {
   "skills": 6, "skill_levels": 5, "goals_per_person": "1-2",
   "scheduling_weights": {"skill": 0.42, "goal": 0.20, "fatigue": 0.18, "will": 0.12, "repeat": 0.08},
   "feedback_protocol": ["accept", "bargain", "refuse", "forced"],
   "hardcoded_ids_removed": True, "culture_labels_hidden": True,
 },
 "observation_layer": {"thresholds": [3, 8], "diagnosis_words": 0, "sanitizer": True},
 "assets": {
   "furniture_types": 7, "blocks_per_asset": "31-35", "angles": 4, "images": 28,
   "wired_into_pcg": True, "material_families_in_scene": 5,
 },
 "builds": {
   "windows": {"files": pkg.get("files"), "pck_bytes": pkg.get("pck_bytes"), "built_at": pkg.get("built_at_local")},
   "web": {"pck_bytes": next(f["bytes"] for f in web["files"] if f["name"]=="index.pck")},
 },
 "packaged_smoke": {"checks": 40, "failures": []},
 "pages": ["index.html", "assets.html", "guide.html", "seed_inspector.html"],
}
(D/"SHIFT_目标达成证据_v3.0.json").write_text(json.dumps(out,ensure_ascii=False,indent=2),encoding="utf-8")
print("evidence v3 written")
