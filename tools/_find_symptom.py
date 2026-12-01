import json
from pathlib import Path
d=json.load(open(r"D:\shift-pixel\prototype\data\psyche\conditions.json",encoding="utf-8"))
for c in d["conditions"]:
    for field in ["observable","needs","stressors"]:
        for item in c.get(field,[]):
            if "症状" in item or any(w in item for w in ["抑郁","焦虑","障碍","诊断","躯体化"]):
                print(f'{c["id"]}.{field}: {item}')
for k,v in d["defenses"].items():
    for item in v.get("observable",[]):
        if "症状" in item or any(w in item for w in ["抑郁","焦虑","障碍","诊断"]):
            print(f'defense.{k}: {item}')
