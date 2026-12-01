extends RefCounted
## MOSS 式可审计决策记录层（Memory-Orchestrated Semantic System 精简版）。
##
## 用户确认 Q4 指 arXiv:2607.04391 的 Memory-Orchestrated Semantic System：
##   符号层拥有状态、检索与判定；模型只在候选集内打分；全链路可审计。
##
## 本文件实现它的三个核心承诺：
##   1. 每次决策写成一条结构化记录（不是自然语言日志），可 SQL 式查询
##   2. 检索在符号层执行，不经过模型（deterministic recall）
##   3. 任何一条最终决定都能回溯到：哪个候选、哪条规则、哪个防御、哪个条件、哪个模型版本
##
## 存储：JSONL（人可读、可用任何工具查询）。真实 MOSS 用 SQLite；这里保持零依赖，
## 因为原型要能在没有数据库的机器上跑。

const LOG_PATH := "user://decision_audit.jsonl"
const IN_MEMORY_LIMIT := 2000

var records: Array = []
var _file: FileAccess = null


## ─────────── 写入 ───────────

## 记录一次决策。
## entry 应包含：turn / shift / resident / candidates / chosen / reason / defence / condition
func log_decision(entry: Dictionary) -> void:
	var rec := {
		"schema": "SHIFT-audit-v1",
		"ts": Time.get_datetime_string_from_system(),
		"turn": int(entry.get("turn", 0)),
		"shift": int(entry.get("shift", 0)),
		"resident_id": str(entry.get("resident_id", "")),
		"resident_name": str(entry.get("resident_name", "")),
		"task": str(entry.get("task", "")),
		"approach": str(entry.get("approach", "")),
		"records_mode": str(entry.get("records_mode", "")),
		"condition": str(entry.get("condition", "")),
		"defence_id": str(entry.get("defence_id", "")),
		"defence_active": bool(entry.get("defence_active", false)),
		"candidates": entry.get("candidates", []),
		"chosen": str(entry.get("chosen", "")),
		"chosen_legal": bool(entry.get("chosen_legal", true)),
		"rule_pick": str(entry.get("rule_pick", "")),
		"model_pick": str(entry.get("model_pick", "")),
		"model_version": str(entry.get("model_version", "none")),
		"model_confidence": float(entry.get("model_confidence", 0.0)),
		"agreement": bool(entry.get("agreement", true)),
		"fallback_reason": str(entry.get("fallback_reason", "")),
	}
	records.append(rec)
	if records.size() > IN_MEMORY_LIMIT:
		records.pop_front()
	_append(rec)


func _append(rec: Dictionary) -> void:
	if _file == null:
		_file = FileAccess.open(LOG_PATH, FileAccess.READ_WRITE)
		if _file == null:
			_file = FileAccess.open(LOG_PATH, FileAccess.WRITE)
		if _file == null:
			return
		_file.seek_end()
	_file.store_line(JSON.stringify(rec))
	_file.flush()


## ─────────── 检索（符号层，不经模型）───────────

## 按条件筛选记录。这是 MOSS「检索在符号层执行」的最小实现：
## 给定谓词，直接扫描结构化记录，不调用任何模型。
func query(predicate: Callable) -> Array:
	var out: Array = []
	for r in records:
		if predicate.call(r):
			out.append(r)
	return out


## 某个角色在某个班次里的所有决策
func by_resident(resident_id: String, shift: int = -1) -> Array:
	return query(func(r):
		return str(r.resident_id) == resident_id and (shift < 0 or int(r.shift) == shift))


## 所有「规则与模型不一致」的记录——最需要人看的那些
func disagreements() -> Array:
	return query(func(r): return not bool(r.agreement))


## 所有触发了防御的决策
func with_active_defence() -> Array:
	return query(func(r): return bool(r.defence_active))


## 所有被合法性层拦下的候选
func blocked_candidates() -> Array:
	var out: Array = []
	for r in records:
		for c in r.candidates:
			if not bool(c.get("legal", true)):
				out.append({"resident": r.resident_name, "turn": r.turn,
							"candidate": c.get("id", ""), "reason": c.get("blocked_by", "")})
	return out


## ─────────── 审计报告 ───────────

## 一条记录的可读还原：给定 turn + resident，返回完整决策链。
func reconstruct(turn: int, resident_id: String) -> Dictionary:
	for r in records:
		if int(r.turn) == turn and str(r.resident_id) == resident_id:
			return {
				"who": r.resident_name,
				"when": "第 %d 班 第 %d 段" % [int(r.shift) + 1, int(r.turn) + 1],
				"assignment": "%s / %s / %s" % [r.task, r.approach, r.records_mode],
				"state": {"condition": r.condition, "defence": r.defence_id,
						   "defence_active": r.defence_active},
				"candidates": r.candidates,
				"decided": r.chosen,
				"why": {
					"rule_pick": r.rule_pick,
					"model_pick": r.model_pick,
					"model_version": r.model_version,
					"confidence": r.model_confidence,
					"agreement": r.agreement,
					"fallback": r.fallback_reason,
				},
				"auditable": true,
			}
	return {}


## 统计摘要：给 UI 的头部用
func summary() -> Dictionary:
	var n := records.size()
	if n == 0:
		return {"records": 0}
	var agree := 0
	var defence_on := 0
	var fallback := 0
	for r in records:
		if bool(r.agreement):
			agree += 1
		if bool(r.defence_active):
			defence_on += 1
		if not str(r.fallback_reason).is_empty():
			fallback += 1
	return {
		"records": n,
		"agreement_rate": snappedf(float(agree) / float(n), 0.01),
		"defence_active_rate": snappedf(float(defence_on) / float(n), 0.01),
		"fallback_rate": snappedf(float(fallback) / float(n), 0.01),
	}


func clear() -> void:
	records.clear()
	if FileAccess.file_exists(LOG_PATH):
		var f = FileAccess.open(LOG_PATH, FileAccess.WRITE)
		if f != null:
			f.close()
