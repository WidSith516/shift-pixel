from pathlib import Path
t=Path(r"D:\shift-pixel\.tmp_et.txt").read_text(encoding="utf-8",errors="replace")
checks={
 "has_career_label": "档案结论" in t,
 "has_community_label": "在场者的版本" in t,
 "has_observer_label": "值班记录的版本" in t,
 "has_covers_limits": t.count("覆盖不到")>=3,
 "no_omniscience_claim": "这就是全部的真相" not in t,
}
import json
Path(r"D:\shift-pixel\.tmp_et_checks.json").write_text(json.dumps(checks,ensure_ascii=False,indent=1),encoding="utf-8")
lines=[l for l in t.splitlines() if l.strip()]
Path(r"D:\shift-pixel\.tmp_et_lines.json").write_text(json.dumps(lines,ensure_ascii=False,indent=1),encoding="utf-8")
print("checks written")
