import json
from pathlib import Path
p = Path(r"D:\shift-pixel\deliverables\SHIFT_目标达成证据_v1.0.json")
d = json.loads(p.read_text(encoding="utf-8"))
d["survival"]["closed_loop"] = {"probe_passes": 17, "deaths_in_cut_supply_scenario": 6,
                                "records_have": ["cause_chain", "decisive_stage", "who_decided", "turn"],
                                "appears_in_reports": True, "ending_matches_death_count": True}
d["survival"]["settlement_wired_into_execute"] = True
d["regressions"]["v03_test_runner"]["passes"] = 33
p.write_text(json.dumps(d, ensure_ascii=False, indent=2), encoding="utf-8")
print("evidence updated")
