from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\sim.gd")
src = p.read_text(encoding="utf-8")
old = '''func default_board() -> Dictionary:
	var pattern = ["ration", "maintenance", "care", "archive", "rest", "water"]
	var assignments = {}
	for i in range(state.residents.size()):
		assignments[state.residents[i].id] = {"task":pattern[i % pattern.size()], "approach":"offer"}
	return {"assignments":assignments,"route":"staggered","allocation":"equal","records":"preserve", "isolate":"", "reason":"", "attribution":"unknown"}'''
new = '''func default_board() -> Dictionary:
	# 不再按固定顺序轮转。按技能熟练度 / 目标 / 疲劳 / 意愿加权调度。
	var director = preload("res://role_director.gd").new()
	var capacity = {"ration": 2, "water": 2, "maintenance": 2, "archive": 2, "care": 2, "liaison": 1}
	var sched: Dictionary = director.schedule(state.residents, capacity, float(state.get("hour", 0.0)))
	var assignments = {}
	for pid in sched:
		var task := str(sched[pid].task)
		assignments[pid] = {"task": task, "approach": "offer", "score": float(sched[pid].score),
			"reason": str(sched[pid].detail.get("goal_note", ""))}
	return {"assignments":assignments,"route":"staggered","allocation":"equal","records":"preserve", "isolate":"", "reason":"", "attribution":"unknown"}'''
if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("board patched")
else:
    print("ANCHOR NOT FOUND")
