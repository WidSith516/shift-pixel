extends RefCounted
## 防御机制驱动引擎（客体关系取向）。
##
## 设计依据（用户确认）：
##  - 18 种防御，带完整参数
##  - 数值参数 + 事件累积触发
##  - 行为焦点是「行为模式与频率」，不是单个症状标签
##  - 防御有作用对象：防谁、防什么
##
## 运行逻辑：
##   事件进来 → 检查是否命中某防御的触发情境 → 累积分
##   → 分数过阈值 → 进入防御状态（持续 N 段）
##   → 状态改变可观察行为、关系影响、产出
##   → 被点破时按 when_named 反应，强度按 escalation 放大

const DEF_PATH := "res://data/psyche/defenses.json"

var defenses: Dictionary = {}
var target_types: Dictionary = {}
var protect_types: Dictionary = {}

func setup() -> void:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(DEF_PATH))
	if not parsed is Dictionary:
		return
	target_types = parsed.get("target_types", {})
	protect_types = parsed.get("protect_types", {})
	for d in parsed.get("defenses", []):
		defenses[str(d.get("id", ""))] = d

func all_ids() -> Array:
	var out: Array = defenses.keys()
	out.sort()
	return out

func get_defense(id: String) -> Dictionary:
	return defenses.get(id, {})

## ─────────── 行为谱 ───────────

## 每个人一份行为谱：记录每类行为的频率、最近发生段、强度累积
static func init_behavior_spectrum() -> Dictionary:
	return {
		"entries": {},
		"total_events": 0,
	}

## 记一次行为。kind 是防御 id 或中性行为 id
static func record_behavior(spectrum: Dictionary, kind: String, intensity: float, segment: int) -> void:
	if not spectrum.has("entries"):
		spectrum["entries"] = {}
	var entries: Dictionary = spectrum.entries
	if not entries.has(kind):
		entries[kind] = {
			"count": 0,
			"intensity_sum": 0.0,
			"first_segment": segment,
			"last_segment": segment,
			"segments": [],
		}
	var e: Dictionary = entries[kind]
	e["count"] = int(e.get("count", 0)) + 1
	e["intensity_sum"] = snappedf(float(e.get("intensity_sum", 0.0)) + intensity, 0.01)
	e["last_segment"] = segment
	var segs: Array = e.get("segments", [])
	segs.append(segment)
	e["segments"] = segs
	spectrum["total_events"] = int(spectrum.get("total_events", 0)) + 1

## 行为谱 → 频率与强度摘要（给 UI 用）
func spectrum_summary(spectrum: Dictionary) -> Array:
	var entries: Dictionary = spectrum.get("entries", {})
	var out: Array = []
	for kind in entries:
		var e: Dictionary = entries[kind]
		var count := int(e.get("count", 0))
		if count <= 0:
			continue
		var avg := float(e.get("intensity_sum", 0.0)) / float(count)
		var def := get_defense(str(kind))
		out.append({
			"id": str(kind),
			"label": str(def.get("label", kind)) if not def.is_empty() else str(kind),
			"count": count,
			"avg_intensity": snappedf(avg, 0.01),
			"first_segment": int(e.get("first_segment", 0)),
			"last_segment": int(e.get("last_segment", 0)),
			"frequency": snappedf(float(count) / maxf(1.0, float(int(e.get("last_segment", 0)) - int(e.get("first_segment", 0)) + 1)), 0.01),
		})
	out.sort_custom(func(a, b): return int(a.count) > int(b.count))
	return out

## ─────────── 触发与状态 ───────────

## 初始化一个人的防御状态
static func init_state() -> Dictionary:
	return {
		"accumulators": {},
		"active": {},
		"history": [],
	}

## 一个事件进来，看是否命中任何防御的触发情境
## event_kind: 如 "asked_feeling" / "ignored" / "forced" / "praised" / "conflict"
## context: {target_id, place_id, segment, intensity}
func feed_event(state: Dictionary, event_tags: Array, context: Dictionary) -> Array:
	var triggered: Array = []
	var seg := int(context.get("segment", 0))
	var intensity := float(context.get("intensity", 1.0))
	for id in defenses:
		var d: Dictionary = defenses[id]
		var triggers: Array = d.get("triggers", [])
		var hit := false
		for tag in event_tags:
			for tr in triggers:
				if _tag_matches(str(tag), str(tr)):
					hit = true
					break
			if hit:
				break
		if not hit:
			continue
		# 累积分：基础 1.0 × 强度 × 该防御的敏感度
		var params: Dictionary = d.get("params", {})
		var acc: Dictionary = state.get("accumulators", {})
		var cur := float(acc.get(str(id), 0.0))
		cur += 1.0 * intensity
		acc[str(id)] = cur
		state["accumulators"] = acc
		var threshold := float(params.get("threshold", 3))
		if cur >= threshold and not (state.get("active", {}) as Dictionary).has(str(id)):
			var active: Dictionary = state.get("active", {})
			active[str(id)] = {
				"started": seg,
				"remaining": int(params.get("duration_segments", 2)),
				"intensity": float(params.get("intensity", 0.5)),
				"target_type": str(d.get("target", "self")),
				"protects": d.get("protects", []),
			}
			state["active"] = active
			acc[str(id)] = 0.0
			triggered.append(str(id))
	return triggered

func _tag_matches(tag: String, trigger: String) -> bool:
	# 简单的语义匹配：标签或触发描述互相包含关键词
	if tag == trigger:
		return true
	var keys := ["感受", "冷淡", "比较", "独处", "示弱", "拒绝", "沉重", "哭", "否定", "无事",
		"质疑", "关心", "指出", "帮助", "坏", "换班", "回忆", "痛苦", "表达", "房间",
		"提起", "相遇", "表态", "感谢", "交接", "催", "加班", "冲突", "疼痛", "陌生",
		"人多", "背后", "忽视", "犯错", "离开", "任务", "照顾", "强制", "不公平", "权力"]
	for k in keys:
		if tag.contains(k) and trigger.contains(k):
			return true
	return false

## 推进一段：活跃防御的剩余时长减一
static func tick(state: Dictionary) -> Array:
	var expired: Array = []
	var active: Dictionary = state.get("active", {})
	var to_remove: Array = []
	for id in active:
		var a: Dictionary = active[id]
		a["remaining"] = int(a.get("remaining", 0)) - 1
		if int(a["remaining"]) <= 0:
			to_remove.append(str(id))
	for id in to_remove:
		active.erase(id)
		expired.append(id)
	state["active"] = active
	return expired

## 当前活跃的防御（给 UI 与结算用）
func active_list(state: Dictionary) -> Array:
	var out: Array = []
	var active: Dictionary = state.get("active", {})
	for id in active:
		var d := get_defense(str(id))
		var a: Dictionary = active[id]
		out.append({
			"id": str(id),
			"label": str(d.get("label", id)),
			"observable": d.get("observable", []),
			"cost": str(d.get("cost", "")),
			"protects": d.get("protects", []),
			"target_type": str(a.get("target_type", "self")),
			"target_label": str((target_types.get(str(a.get("target_type", "self")), {}) as Dictionary).get("label", "")),
			"remaining": int(a.get("remaining", 0)),
			"intensity": float(a.get("intensity", 0.0)),
		})
	return out

## 被点破：按 when_named 反应，强度按 escalation 放大
func confront(state: Dictionary, defense_id: String) -> Dictionary:
	var d := get_defense(defense_id)
	if d.is_empty():
		return {"ok": false}
	var params: Dictionary = d.get("params", {})
	var esc := float(params.get("escalation", 1.4))
	var active: Dictionary = state.get("active", {})
	if active.has(defense_id):
		var a: Dictionary = active[defense_id]
		a["intensity"] = snappedf(float(a.get("intensity", 0.5)) * esc, 0.01)
		a["remaining"] = int(a.get("remaining", 1)) + 1
		active[defense_id] = a
		state["active"] = active
	var hist: Array = state.get("history", [])
	hist.append({"defense": defense_id, "named": true, "segment": int(state.get("segment", 0))})
	state["history"] = hist
	return {
		"ok": true,
		"reaction": str(d.get("when_named", "")),
		"intensity": float((active.get(defense_id, {}) as Dictionary).get("intensity", 0.0)),
		"relation_impact": float(params.get("relation_impact", 0.0)) * esc,
	}

## 防御对关系的总影响（一段结算时调用）
func relation_impact(state: Dictionary) -> float:
	var total := 0.0
	var active: Dictionary = state.get("active", {})
	for id in active:
		var d := get_defense(str(id))
		var params: Dictionary = d.get("params", {})
		total += float(params.get("relation_impact", 0.0))
	return snappedf(total, 0.01)

## 防御对产出的影响（防御越强，越难专心）
func output_impact(state: Dictionary) -> float:
	var penalty := 0.0
	var active: Dictionary = state.get("active", {})
	for id in active:
		var a: Dictionary = active[id]
		penalty += float(a.get("intensity", 0.0)) * 0.35
	return snappedf(clampf(1.0 - penalty, 0.35, 1.0), 0.01)

## 玩家能看到的层：按行为频率与持续时间决定
## 不是「有病/没病」，是「这个行为出现了几次、持续多久」
func visible_layer(state: Dictionary, spectrum: Dictionary) -> Dictionary:
	var summary := spectrum_summary(spectrum)
	var total := int(spectrum.get("total_events", 0))
	var kinds := summary.size()
	# 层 1：什么都没有
	if total == 0:
		return {"layer": 0, "summary": [], "note": ""}
	# 层 2：有重复行为但未成模式
	if kinds == 1 and int(summary[0].count) < 3:
		return {"layer": 1, "summary": summary, "note": ""}
	# 层 3：至少一种行为重复 3 次以上
	var repeated := 0
	for s in summary:
		if int(s.count) >= 3:
			repeated += 1
	if repeated == 0:
		return {"layer": 1, "summary": summary, "note": ""}
	# 层 4：多种行为成模式
	if repeated >= 2:
		return {"layer": 3, "summary": summary, "note": ""}
	return {"layer": 2, "summary": summary, "note": ""}