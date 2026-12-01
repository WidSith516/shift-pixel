import json
import pathlib

ROOT = pathlib.Path(r"D:\shift-pixel\prototype\data\psyche")
out = pathlib.Path(r"D:\shift-pixel\deliverables\psyche_data_dump.json")

dumps = {}
for name in ["conditions.json", "defenses.json"]:
    d = json.loads((ROOT / name).read_text(encoding="utf-8"))
    dumps[name] = d

# 摘要：把 label/observable/triggers/protects 打出来，避免乱码（用 ensure_ascii=False）
lines = []
cond = dumps["conditions.json"]["conditions"]
lines.append(f"=== conditions ({len(cond)}) ===")
for c in cond:
    lines.append(f"- {c['id']} | {c.get('label','')} | defenses={list(c.get('defenses',{}).keys())}")
    for o in (c.get("observable") or [])[:2]:
        lines.append(f"    obs: {o}")
    for n in (c.get("needs") or [])[:2]:
        lines.append(f"    need: {n}")
    for st in (c.get("stressors") or [])[:2]:
        lines.append(f"    stressor: {st}")

dfs = dumps["defenses.json"]["defenses"]
lines.append("")
lines.append(f"=== defenses ({len(dfs)}) ===")
for x in dfs:
    p = x.get("params", {})
    lines.append(
        f"- {x['id']} | {x.get('label','')} | target={x.get('target','')} "
        f"| threshold={p.get('threshold')} intensity={p.get('intensity')} relief={p.get('relief')}"
    )
    lines.append(f"    protects: {x.get('protects')}")
    lines.append(f"    triggers: {x.get('triggers')}")
    lines.append(f"    cost: {x.get('cost')}")

txt = "\n".join(lines)
out.write_text(txt, encoding="utf-8")
print("dumped", len(lines), "lines ->", out)
