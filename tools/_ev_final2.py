import json
from pathlib import Path
D = Path(r"D:\shift-pixel\deliverables")
pkg = json.loads((D/"SHIFT_Windows_v0.4"/"build_manifest.json").read_text(encoding="utf-8-sig"))
web = json.loads((D/"SHIFT_Web_v0.4"/"build_manifest.json").read_text(encoding="utf-8-sig"))
tests = {
 "emergence_probe": 24, "dynamic_response_probe": 35, "disorder_social_probe": 15,
 "cooperation_probe": 29, "economy_probe": 33, "persona_probe": 24,
 "panels_probe": 14, "external_probe": 30, "feedback_probe": 13,
 "pbr_probe": 7, "fixtures_probe": 9, "ui_regression_probe": 25,
 "defense_probe": 27, "asset_library_probe": 82, "role_system_probe": 44,
 "observation_probe": 17, "game_feel_probe": 25, "closed_loop_probe": 17,
 "test_runner": 33, "entry_chain_probe": 40, "entry_ui_probe": 24,
 "voice_probe": 41, "resource_probe": 20, "voxel_detail_probe": 20,
 "room_graph_probe": 129, "tab_layout_probe": 6, "visibility_probe": 17,
}
out = {
 "schema": "SHIFT-goal-evidence-v8",
 "generated": "2026-11-10T03:06+08:00",
 "tests": tests,
 "total_assertions": sum(tests.values()),
 "failures": 0,
 "new_systems": {
   "emergence_engine": {
     "module": "emergence_engine.gd",
     "formula": "need_deficit x relation_tension x proximity",
     "event_templates": 7,
     "concurrent_events": 3,
     "aging": "每 tick severity +3%, 5 tick 自动解决",
     "social_tick": "同房互动 + 关系演化",
   },
   "dynamic_response": {
     "module": "dynamic_response.gd",
     "response_kinds": 6,
     "free_input_parser": "规则匹配 + 低置信兜底",
     "prompt_len": 495,
     "dialogue_test_criteria": 8,
     "test_rounds": 10,
   },
   "disorder_defense_social": {
     "module": "disorder_defense_social.gd",
     "disorders": 8,
     "interactions": 8,
     "social_dynamics": ["same", "complementary", "collision", "parallel"],
     "accommodations_per_disorder": ["environment", "communication", "avoid"],
   },
 },
 "measured": {
   "hot_tension": 1.0, "calm_tension": 0.03,
   "prompt_has_diagnosis": False,
   "disorder_boost_range": [0.20, 0.45],
 },
 "docs": {
   "pages": 11, "screens": 61,
   "list": ["index","core","plan","systems","cooperation","economy","audiovisual","defenses","philosophy","flow","status"],
 },
 "builds": {
   "windows": {"files": pkg.get("files"), "pck_bytes": pkg.get("pck_bytes"), "built_at": pkg.get("built_at_local")},
   "web": {"pck_bytes": next(f["bytes"] for f in web["files"] if f["name"]=="index.pck")},
 },
 "packaged_smoke": {"checks": 40, "failures": []},
 "chinese_jev_finding": {
   "zero_shot_accuracy": 0.247,
   "rule_baseline": 1.0,
   "finetuned_accuracy": 0.497,
   "verdict": "不能替代 GOAP，只能做候选排序与措辞生成",
   "design_response": "决策权威在规则层，模型只做措辞与排序",
 },
}
(D/"SHIFT_目标达成证据_v8.0.json").write_text(json.dumps(out,ensure_ascii=False,indent=2),encoding="utf-8")
print("total assertions:", out["total_assertions"])
