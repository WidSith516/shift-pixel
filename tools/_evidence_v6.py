import json
from pathlib import Path
D = Path(r"D:\shift-pixel\deliverables")
pkg = json.loads((D/"SHIFT_Windows_v0.4"/"build_manifest.json").read_text(encoding="utf-8-sig"))
web = json.loads((D/"SHIFT_Web_v0.4"/"build_manifest.json").read_text(encoding="utf-8-sig"))
out = {
 "schema": "SHIFT-goal-evidence-v6",
 "generated": "2026-11-09T17:12+08:00",
 "summary": "全部数据层系统已接通界面与实机，形成可玩闭环",
 "tests": {
   "persona_probe": 24, "panels_probe": 14, "external_probe": 30,
   "feedback_probe": 13, "pbr_probe": 7, "ui_regression_probe": 25,
   "defense_probe": 27, "asset_library_probe": 82, "role_system_probe": 44,
   "observation_probe": 17, "game_feel_probe": 25, "closed_loop_probe": 17,
   "test_runner": 33, "entry_chain_probe": 40, "entry_ui_probe": 24,
   "voice_probe": 41, "resource_probe": 20, "voxel_detail_probe": 20,
   "room_graph_probe": 129, "tab_layout_probe": 6, "visibility_probe": 17,
 },
 "total_assertions": 655,
 "failures": 0,
 "new_this_round": {
   "persona_adapter": {"backend": ["offline_mock", "remote", "local"], "validation": ["decision", "diagnosis_filter", "length", "no_world_facts"]},
   "collection_ui": {"rooms_selectable": 20, "residents_selectable": 8, "executes": True},
   "inventory_ui": {"kinds": 6, "shows_gap": True, "register_all": True},
   "external_zone": {"zones": 3, "total_nodes": 81, "expedition": True},
   "feedback_player": {"events": 7, "toast_cap": 6, "pulse": True},
   "pbr": {"textures": 24, "materials": 16, "graybox_bound": 7},
   "ui_regression": {"tabs": ["场景", "人物", "报告"], "buttons": 33, "panels": 4},
 },
 "builds": {
   "windows": {"files": pkg.get("files"), "pck_bytes": pkg.get("pck_bytes"), "built_at": pkg.get("built_at_local")},
   "web": {"pck_bytes": next(f["bytes"] for f in web["files"] if f["name"]=="index.pck")},
 },
 "packaged_smoke": {"checks": 40, "failures": []},
 "remaining": [
   "建筑构件 6 类未摆进灰盒场景（模型与图鉴已有）",
   "生活杂物 6 种未摆进房间作为资源点视觉（模型已有）",
 ],
}
(D/"SHIFT_目标达成证据_v6.0.json").write_text(json.dumps(out,ensure_ascii=False,indent=2),encoding="utf-8")
print("evidence v6 written")
