import io, sys, pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\sim.gd")
s = p.read_text(encoding="utf-8")
orig = s

# ---------------------------------------------------------------- patch 1
old1 = '''	for pid in sched:
		var task := str(sched[pid].task)
		assignments[pid] = {"task": task, "approach": "offer", "score": float(sched[pid].score),
			"reason": str(sched[pid].detail.get("goal_note", ""))}
	return {"assignments":assignments,'''
new1 = '''	for pid in sched:
		var task := str(sched[pid].task)
		assignments[pid] = {"task": task, "approach": "offer", "score": float(sched[pid].score),
			"reason": str(sched[pid].detail.get("goal_note", ""))}
	# 已死亡 / 未被调度到的居民也必须出现在板面上。
	# 否则 validate_board 会以「缺少安排」拒绝执行，整局在有人死亡后永久卡死（实测复现）。
	for p in state.residents:
		if not assignments.has(p.id):
			var dead := bool(p.get("dead", false))
			assignments[p.id] = {"task": "rest", "approach": "offer", "score": 0.0,
				"reason": "已死亡：不再安排工作" if dead else "未被调度：本段待定"}
	return {"assignments":assignments,'''
assert old1 in s
s = s.replace(old1, new1, 1)

# ---------------------------------------------------------------- patch 2
old2 = '''	var assignments = board.get("assignments",{})
	for p in state.get("residents",[]):
		if not assignments.has(p.id):'''
new2 = '''	var assignments = board.get("assignments",{})
	for p in state.get("residents",[]):
		# 死亡居民不再需要安排：要求给死者排班会让人一死就再也交不出板。
		if bool(p.get("dead", false)):
			continue
		if not assignments.has(p.id):'''
assert old2 in s
s = s.replace(old2, new2, 1)

# ---------------------------------------------------------------- patch 3
old3 = '''	var actions = {}
	for p in state.residents:
		var a: Dictionary = board.assignments[p.id]
		var task = str(a.task)'''
new3 = '''	var actions = {}
	for p in state.residents:
		if bool(p.get("dead", false)):
			# 死亡居民不再出工、不再消耗、不再产生新陈述；死亡本身由 survival 层与 reports 记录。
			actions[p.id] = "dead"
			p.last_action = "已死亡"
			continue
		var a: Dictionary = board.assignments[p.id]
		var task = str(a.task)'''
assert old3 in s
s = s.replace(old3, new3, 1)

p.write_text(s, encoding="utf-8")
print("patched sim.gd, delta bytes:", len(s) - len(orig))
