import json
from pathlib import Path
p = Path(r"D:\shift-pixel\deliverables\SHIFT_目标达成证据_v2.0.json")
d = json.loads(p.read_text(encoding="utf-8"))
d["tests"]["total_assertions"] = 556
d["text_rewrite"] = {
  "multi_source_orders": {"shifts": 3, "sources_each": 3, "legacy_fallback_used": 0},
  "dual_phase_labels": ["行动中 / 在干", "规划 / 还没上工", "复盘 / 这一段过了"],
  "dual_task_labels": 7,
  "reports_all_attributed": True,
  "ending_three_versions": True,
  "entry_chain_jargon_removed": True,
}
d["verification"] = {
  "packaged_v03": {"checks": 40, "failures": []},
  "packaged_graybox": {"diagnostics": [], "major_rooms": 20},
  "web_entry": "SHIFT · 交班之后",
  "web_graybox": "SHIFT · 双层PCG灰盒 / v3 分区组团",
  "console_404": 0,
}
p.write_text(json.dumps(d, ensure_ascii=False, indent=2), encoding="utf-8")
print("evidence v2 updated")
