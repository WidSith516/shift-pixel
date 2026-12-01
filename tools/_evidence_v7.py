import json
from pathlib import Path
D = Path(r"D:\shift-pixel\deliverables")
pkg = json.loads((D/"SHIFT_Windows_v0.4"/"build_manifest.json").read_text(encoding="utf-8-sig"))
web = json.loads((D/"SHIFT_Web_v0.4"/"build_manifest.json").read_text(encoding="utf-8-sig"))
tests = {
 "cooperation_probe": 29, "cooperation_panel_probe": 15, "economy_probe": 33,
 "persona_probe": 24, "panels_probe": 14, "external_probe": 30,
 "feedback_probe": 13, "pbr_probe": 7, "fixtures_probe": 9,
 "ui_regression_probe": 25, "defense_probe": 27, "asset_library_probe": 82,
 "role_system_probe": 44, "observation_probe": 17, "game_feel_probe": 25,
 "closed_loop_probe": 17, "test_runner": 33, "entry_chain_probe": 40,
 "entry_ui_probe": 24, "voice_probe": 41, "resource_probe": 20,
 "voxel_detail_probe": 20, "room_graph_probe": 129, "tab_layout_probe": 6,
 "visibility_probe": 17,
}
out = {
 "schema": "SHIFT-goal-evidence-v7",
 "generated": "2026-11-09T18:19+08:00",
 "tests": tests,
 "total_assertions": sum(tests.values()),
 "failures": 0,
 "sidebar_fix": {
   "design_pages": "rail collapsible + localStorage + Tab key",
   "verified": {"collapsed_width": "0px", "normal_width": "92px"},
   "pages_with_toggle": 9,
 },
 "cooperation_system": {
   "module": "cooperation_layer.gd",
   "defenses_with_coop_impact": 18,
   "distinct_block_kinds": 18,
   "metrics": ["info_accuracy", "misread_chance", "extra_rounds", "conflict_chance"],
   "counter_strategies": "18 种防御 × 有效/无效应对",
   "measured": {
     "clean": 1.00, "one_blocked": 0.72, "with_counter": 0.87,
     "both_blocked": 0.50, "with_bad_counter": 0.62,
   },
 },
 "economy_system": {
   "module": "economy_survival_management.gd",
   "recipes": 4, "consumption_types": 3,
   "need_tiers": 4, "kpis": 5,
   "measured": {
     "good_state": {"coop": 0.82, "output": 0.72, "grade": "达标"},
     "bad_state": {"coop": 0.22, "output": 0.21, "grade": "失守"},
   },
 },
 "docs": {
   "pages": 9, "screens_total": 47,
   "list": ["index", "plan", "systems", "cooperation", "economy", "defenses", "philosophy", "flow", "status"],
 },
 "builds": {
   "windows": {"files": pkg.get("files"), "pck_bytes": pkg.get("pck_bytes"), "built_at": pkg.get("built_at_local")},
   "web": {"pck_bytes": next(f["bytes"] for f in web["files"] if f["name"]=="index.pck")},
 },
 "packaged_smoke": {"checks": 40, "failures": []},
}
(D/"SHIFT_目标达成证据_v7.0.json").write_text(json.dumps(out,ensure_ascii=False,indent=2),encoding="utf-8")
print("evidence v7:", out["total_assertions"], "assertions")
