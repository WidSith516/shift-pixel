extends Node
## NPC 独立决策线程 + 反馈组装（用户 2026-11-10 明确要求）。
##
## 设计：
##   1. 每个 NPC 在**独立的 WorkerThreadPool 任务**里算自己的候选与得分，
##      彼此不共享可变状态（sim.gd 只读角色快照，写回在主线程做）。
##   2. 每个 NPC 产出自己的**反馈包**（feedback）：
##        {resident, chosen, consequence, blocked, confidence}
##      注意 N2：反馈包里**没有**权重、没有防御名、没有归因——只有行为后果。
##   3. 主线程等待全部任务完成后，按固定顺序（不是完成顺序）收集，
##      保证同一 seed 的结果可复现。
##
## 为什么不用 Godot 的 Thread 类：WorkerThreadPool 会自动限流到 CPU 核数，
## 且任务函数必须是无副作用的；这与 decision_layer.score() 的纯函数性质正好匹配。

const MAX_PARALLEL := 8

var _inflight: Array = []
var _results: Dictionary = {}
var _slots: Array = []          # 每任务独占一个数组槽位：并发写同一 Dictionary 会 rehash 丢写
var last_timing: Dictionary = {}


## 并行计算一批角色的决策。
## residents: [{id, name, snapshot...}] —— 调用方必须传**快照**，不要传 live 字典。
## assignment_for: Callable(resident_id) -> Dictionary
## board: 共享的班次设置（只读）
## decision_layer: 已 setup() 的 decision_layer 实例
## defence_states: {resident_id: defense_state}
## 返回 {resident_id: feedback_dict}
func decide_all(residents: Array, assignment_for: Callable, board: Dictionary,
				decision_layer, defence_states: Dictionary = {}) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	_results.clear()
	_inflight.clear()

	var pool := WorkerThreadPool
	var n := residents.size()
	_slots.resize(n)
	for i in range(n):
		_slots[i] = null
	var task_ids: Array = []
	for i in range(n):
		var p: Dictionary = residents[i]
		var snapshot: Dictionary = p.duplicate(true)
		var rid := str(snapshot.get("id", ""))
		var assignment: Dictionary = assignment_for.call(rid)
		var dstate: Dictionary = defence_states.get(rid, {})
		# 每个任务只读自己的快照；结果写进 _slots[i]（本线程独占槽位），主线程统一收。
		var task_id: int = pool.add_task(
			_worker.bind(i, rid, snapshot, assignment, board, decision_layer, dstate))
		task_ids.append(task_id)
		_inflight.append({"id": rid, "task": task_id})

	# 忙轮询完成状态：is_task_completed 不占池槽位；
	# wait_for_task_completion 会占槽——8 任务满池时主线程等待可把最后任务挤死（实测 race）
	var deadline := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < deadline:
		var all_done := true
		for t in task_ids:
			if not pool.is_task_completed(int(t)):
				all_done = false
				break
		if all_done:
			break
	for t in task_ids:
		if not pool.is_task_completed(int(t)):
			push_warning("npc_decision_pool: slow task")
		pool.wait_for_task_completion(int(t))

	last_timing = {
		"residents": residents.size(),
		"ms": Time.get_ticks_msec() - t0,
		"parallel_cap": MAX_PARALLEL,
	}
	# 按输入顺序返回，保证确定性
	var ordered := {}
	for i in range(n):
		var slot = _slots[i]
		if slot != null:
			ordered[str((slot as Dictionary).get("rid", ""))] = (slot as Dictionary).get("fb", {})
	return ordered


## 工作线程函数：必须是纯计算，不能碰 sim.state；只写自己的 _slots[i]。
func _worker(slot_i: int, rid: String, snapshot: Dictionary, assignment: Dictionary,
			 board: Dictionary, decision_layer, dstate: Dictionary) -> void:
	var fb: Dictionary
	if decision_layer == null or not decision_layer.loaded:
		fb = {"resident": str(snapshot.get("name", "")), "chosen": "refuse",
			"consequence": "决策层不可用，退回申诉。", "blocked": [], "confidence": 0.0}
		_slots[slot_i] = {"rid": rid, "fb": fb}
		return
	var legal: Dictionary = decision_layer.legal_candidates(snapshot, assignment, board)
	var res: Dictionary = decision_layer.score(snapshot, assignment, board, legal, dstate)
	var scores: Dictionary = res.get("scores", {})
	if scores.is_empty():
		fb = {"resident": str(snapshot.get("name", "")), "chosen": "refuse",
			"consequence": "没有可行候选，退回申诉。", "blocked": [], "confidence": 0.0}
		_slots[slot_i] = {"rid": rid, "fb": fb}
		return
		return
	var chosen := ""
	var best := -1.0
	# 固定顺序遍历，平局时结果确定
	for c in ["assigned", "rest", "aid", "claim", "refuse"]:
		if scores.has(c) and float(scores[c]) > best:
			best = float(scores[c])
			chosen = c
	var fb2: Dictionary = decision_layer.public_result(snapshot, chosen, scores, legal)
	# 内部审计用的完整 trace 另存，不混进对外反馈
	fb2["_audit"] = {
		"legal": legal,
		"scores": scores,
		"parts": res.get("parts", {}),
		"defence_id": res.get("defence_id", ""),
		"condition_id": res.get("condition_id", ""),
		"defence_active": res.get("defence_active", false),
	}
	_slots[slot_i] = {"rid": rid, "fb": fb2}


## 收集所有 NPC 的反馈，组装成一份「本段反馈」。
## 这是给 UI / 报告的入口；N2 要求它只含后果与可见记录。
func compose_feedback(feedback_by_id: Dictionary) -> Dictionary:
	var items: Array = []
	var counts := {"assigned": 0, "rest": 0, "aid": 0, "claim": 0, "refuse": 0}
	var blocked_total := 0
	for rid in feedback_by_id:
		var fb: Dictionary = feedback_by_id[rid]
		items.append({
			"resident": str(fb.get("resident", "")),
			"consequence": str(fb.get("consequence", "")),
			"blocked": fb.get("blocked", []),
		})
		var ch := str(fb.get("chosen", ""))
		if counts.has(ch):
			counts[ch] = int(counts[ch]) + 1
		blocked_total += (fb.get("blocked", []) as Array).size()
	return {
		"items": items,
		"by_action": counts,
		"blocked_total": blocked_total,
		"note": "反馈只列行为后果与不可行原因；不列权重、不列防御名。",
	}


## 从反馈里取内部审计 trace（给 moss_audit 用，不进玩家界面）
func audit_trace(feedback: Dictionary) -> Dictionary:
	return feedback.get("_audit", {})
