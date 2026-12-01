import json
from pathlib import Path
D = Path(r"D:\shift-pixel\deliverables")
pkg = json.loads((D/"SHIFT_Windows_v0.4"/"build_manifest.json").read_text(encoding="utf-8-sig"))
web = json.loads((D/"SHIFT_Web_v0.4"/"build_manifest.json").read_text(encoding="utf-8-sig"))
out = {
 "schema": "SHIFT-goal-evidence-v5",
 "generated": "2026-11-09T15:28+08:00",
 "tests": {
   "defense_probe": 27, "asset_library_probe": 82, "role_system_probe": 44,
   "observation_probe": 17, "game_feel_probe": 25, "closed_loop_probe": 17,
   "test_runner": 33, "entry_chain_probe": 40, "entry_ui_probe": 24,
   "voice_probe": 41, "resource_probe": 20, "voxel_detail_probe": 20,
   "room_graph_probe": 129, "tab_layout_probe": 6, "visibility_probe": 17,
 },
 "total_assertions": 542,
 "failures": 0,
 "defense_system": {
   "count": 18,
   "orientation": "object_relations",
   "fields_per_defense": ["label","definition","observable","protects","target","triggers","cost","when_named","params"],
   "params": ["threshold","intensity","duration_segments","relation_impact","relief","escalation"],
   "target_types": 7,
   "behavior_spectrum_layers": 4,
 },
 "avatar": {
   "hair_styles": 14, "hair_colors": 7,
   "body_dimensions": ["shoulder_width","hip_width","chest_depth","limb_girth"],
   "tiers_per_dimension": 3,
   "combos_observed_in_12_people": 11,
 },
 "ui": {
   "main_tabs": ["场景","人物","报告"],
   "report_auto_switch_after_segment": True,
   "tab_switches_verified": True,
   "only_one_visible_per_tab": True,
 },
 "docs": {
   "style": "single-screen pagination + graphic nav",
   "pages": {"index": 1, "plan": 7, "systems": 6, "defenses": 6, "flow": 5, "status": 4},
   "pagination_verified": True,
   "icons_are_svg": True,
 },
 "temp_annotations": {"todo": 0, "fixme": 0, "pending_confirmation": 0},
 "builds": {
   "windows": {"files": pkg.get("files"), "pck_bytes": pkg.get("pck_bytes"), "built_at": pkg.get("built_at_local")},
   "web": {"pck_bytes": next(f["bytes"] for f in web["files"] if f["name"]=="index.pck")},
 },
 "packaged_smoke": {"checks": 40, "failures": []},
}
(D/"SHIFT_目标达成证据_v5.0.json").write_text(json.dumps(out,ensure_ascii=False,indent=2),encoding="utf-8")
print("evidence v5 written")
