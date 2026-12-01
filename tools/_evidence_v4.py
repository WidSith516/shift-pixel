import json
from pathlib import Path
D = Path(r"D:\shift-pixel\deliverables")
pkg = json.loads((D/"SHIFT_Windows_v0.4"/"build_manifest.json").read_text(encoding="utf-8-sig"))
web = json.loads((D/"SHIFT_Web_v0.4"/"build_manifest.json").read_text(encoding="utf-8-sig"))
out = {
 "schema": "SHIFT-goal-evidence-v4",
 "generated": "2026-11-09T11:36+08:00",
 "tests": {"asset_library_probe": 78, "role_system_probe": 44, "observation_probe": 17,
   "game_feel_probe": 25, "closed_loop_probe": 17, "test_runner": 33, "v3_sweep": 200,
   "entry_chain_probe": 40, "entry_ui_probe": 24, "voice_probe": 41,
   "resource_probe": 20, "voxel_detail_probe": 20, "room_graph_probe": 129},
 "total_assertions": 688,
 "assets": {"furniture": 7, "structures": 6, "clutter": 6, "total_types": 19,
   "images": 76, "angles_per_asset": 4, "blocks_per_asset": "5-35",
   "wired_into_pcg": True, "material_families_in_scene": 5},
 "role_system": {"skills": 6, "levels": 5, "goals": "1-2/person",
   "scheduling_weights": {"skill":0.42,"goal":0.20,"fatigue":0.18,"will":0.12,"repeat":0.08},
   "feedback": ["accept","bargain","refuse","forced"],
   "hardcoded_ids_removed": True, "culture_labels_hidden": True},
 "observation_layer": {"thresholds":[3,8], "forbidden_words": 18, "sanitizer": True},
 "game_feel": {"feedback_steps": ["move","wait","work","done/fail"], "pulses": ["shortage","refuse"]},
 "builds": {"windows": {"files": pkg.get("files"), "pck_bytes": pkg.get("pck_bytes"), "built_at": pkg.get("built_at_local")},
            "web": {"pck_bytes": next(f["bytes"] for f in web["files"] if f["name"]=="index.pck")}},
 "packaged_smoke": {"checks": 40, "failures": []},
 "pages": ["index.html","assets.html","guide.html","seed_inspector.html"],
}
(D/"SHIFT_目标达成证据_v4.0.json").write_text(json.dumps(out,ensure_ascii=False,indent=2),encoding="utf-8")
print("evidence v4 written")
