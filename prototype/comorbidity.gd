extends RefCounted
## 共病系统：一个角色最多两种障碍，主次权重。
##
## 设计依据（用户确认）：
##  - 最多两种
##  - 主次权重 1.0 / 0.6
##  - 加权叠加行为与防御映射
##
## 与 v1 的区别：
##   v1 每人 1 种障碍，行为与防御都从单一障碍取
##   现在每人 1–2 种，行为按权重混合，防御按权重合并

const CONDITIONS_PATH := "res://data/psyche/conditions.json"

static var conditions: Dictionary = {}

static func setup() -> void:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(CONDITIONS_PATH))
	if not parsed is Dictionary:
		return
	for c in parsed.get("conditions", []):
		conditions[str(c.get("id", ""))] = c

static func all_ids() -> Array:
	var out: Array = conditions.keys()
	out.sort()
	return out

## 生成一个人的障碍组合
## 返回 [{id, weight, role}]，最多 2 个
static func make_comorbid(seed_value: int, primary_pool: Array = []) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ 0x5bd1e995
	var ids: Array = primary_pool
	if ids.is_empty():
		return []
	# 主障碍
	var primary := str(ids[rng.randi_range(0, ids.size() - 1)])
	var out: Array = [{"id": primary, "weight": 1.0, "role": "primary"}]
	# 次要：60% 概率
	if rng.randf() < 0.6 and ids.size() > 1:
		var candidates: Array = []
		for i in ids:
			if str(i) != primary:
				candidates.append(str(i))
		if not candidates.is_empty():
			var secondary := str(candidates[rng.randi_range(0, candidates.size() - 1)])
			out.append({"id": secondary, "weight": 0.6, "role": "secondary"})
	return out

## 合并两个障碍的可观察行为
## 主障碍行为全保留，次障碍抽取部分
static func merged_observable(combo: Array) -> Array:
	if conditions.is_empty():
		setup()
	var out: Array = []
	for entry in combo:
		var cid := str(entry.id)
		var w := float(entry.weight)
		var c: Dictionary = conditions.get(cid, {})
		var obs: Array = c.get("observable", [])
		# 主障碍：全部；次障碍：按权重取前 60%
		var take := obs.size()
		if w < 1.0:
			take = maxi(2, int(round(float(obs.size()) * w)))
		for i in range(mini(take, obs.size())):
			out.append({"text": str(obs[i]), "source": cid, "weight": w})
	return out

## 合并两个障碍的防御权重
static func merged_defense_weights(combo: Array) -> Dictionary:
	if conditions.is_empty():
		setup()
	var out: Dictionary = {}
	for entry in combo:
		var cid := str(entry.id)
		var w := float(entry.weight)
		var c: Dictionary = conditions.get(cid, {})
		var dm = c.get("defenses", {})
		if dm is Dictionary:
			for did in dm:
				var v := float(dm[did]) * w
				out[str(did)] = snappedf(float(out.get(str(did), 0.0)) + v, 0.01)
		elif dm is Array:
			# v1 兼容：平均分配
			var arr: Array = dm
			if not arr.is_empty():
				var each := 1.0 / float(arr.size()) * w
				for did in arr:
					out[str(did)] = snappedf(float(out.get(str(did), 0.0)) + each, 0.01)
	# 归一化到 1.0
	var total := 0.0
	for k in out:
		total += float(out[k])
	if total > 0.0:
		for k in out:
			out[k] = snappedf(float(out[k]) / total, 0.01)
	return out

## 合并需求与压力源
static func merged_needs(combo: Array) -> Dictionary:
	if conditions.is_empty():
		setup()
	var needs: Array = []
	var stressors: Array = []
	for entry in combo:
		var c: Dictionary = conditions.get(str(entry.id), {})
		for n in c.get("needs", []):
			if not needs.has(str(n)):
				needs.append(str(n))
		for s in c.get("stressors", []):
			if not stressors.has(str(s)):
				strressors_append(stressors, str(s))
	return {"needs": needs.slice(0, 6), "stressors": stressors.slice(0, 8)}

static func strressors_append(arr: Array, v: String) -> void:
	if not arr.has(v):
		arr.append(v)

## 检查组合是否合法
static func validate_combo(combo: Array) -> Array:
	var issues: Array = []
	if combo.is_empty():
		issues.append("empty_combo")
	if combo.size() > 2:
		issues.append("too_many:%d" % combo.size())
	var seen: Dictionary = {}
	for e in combo:
		var cid := str(e.get("id", ""))
		if not conditions.has(cid):
			issues.append("unknown:%s" % cid)
		if seen.has(cid):
			issues.append("duplicate:%s" % cid)
		seen[cid] = true
		var w := float(e.get("weight", 0.0))
		if w <= 0.0 or w > 1.0:
			issues.append("bad_weight:%s" % cid)
	return issues

## 主障碍与次障碍的权重关系
static func describe(combo: Array) -> Dictionary:
	if combo.is_empty():
		return {}
	var primary: Dictionary = {}
	var secondary: Dictionary = {}
	for e in combo:
		if str(e.get("role", "")) == "primary":
			primary = e
		elif str(e.get("role", "")) == "secondary":
			secondary = e
	var out := {
		"primary": {"id": str(primary.get("id", "")), "label": str((conditions.get(str(primary.get("id", "")), {}) as Dictionary).get("label", ""))},
		"secondary": {},
		"note": "",
	}
	if not secondary.is_empty():
		out.secondary = {"id": str(secondary.get("id", "")), "label": str((conditions.get(str(secondary.get("id", "")), {}) as Dictionary).get("label", ""))}
		out.note = "主障碍决定主要行为，次障碍提供底色。"
	else:
		out.note = "只有一种障碍。"
	return out

## 共病的交互：两种障碍之间可能有冲突
const COMORBID_DYNAMICS := {
	"hypervigilance+social_withdrawal": {"kind": "reinforcing", "note": "警觉让人退开，退开又让人更警觉。"},
	"attachment_anxiety+attachment_avoidance": {"kind": "conflicting", "note": "一个想靠近一个想退，同一个人身上会来回拉。"},
	"perfectionism+learned_helplessness": {"kind": "deadlock", "note": "要求完美，又已经放弃。"},
	"shame_avoidance+emotional_dependency": {"kind": "conflicting", "note": "怕被看见，又怕被丢下。"},
	"control_needs+emotional_dysregulation": {"kind": "volatile", "note": "要控制，又会爆发。"},
	"affective_numbing+somatic_expression": {"kind": "reinforcing", "note": "感觉不到情绪，身体替他说。"},
	"intrusive_memory+avoidance": {"kind": "reinforcing", "note": "记忆越回来，越想躲；越躲，越没有新的经验。"},
	"chronic_suspicion+attachment_anxiety": {"kind": "volatile", "note": "想要亲近，又怀疑每一个好意。"},
}

## 查询两种障碍的交互
static func dynamics(id_a: String, id_b: String) -> Dictionary:
	var key1 := "%s+%s" % [id_a, id_b]
	var key2 := "%s+%s" % [id_b, id_a]
	if COMORBID_DYNAMICS.has(key1):
		return COMORBID_DYNAMICS[key1]
	if COMORBID_DYNAMICS.has(key2):
		return COMORBID_DYNAMICS[key2]
	return {"kind": "neutral", "note": "两种障碍互相独立。"}

## 构建一个人的完整共病画像
static func build_profile(combo: Array) -> Dictionary:
	if combo.is_empty():
		return {}
	var desc := describe(combo)
	var obs := merged_observable(combo)
	var defs := merged_defense_weights(combo)
	var needs := merged_needs(combo)
	var dyn := {}
	if combo.size() == 2:
		dyn = dynamics(str(combo[0].id), str(combo[1].id))
	return {
		"combo": combo.duplicate(true),
		"description": desc,
		"observable": obs,
		"defense_weights": defs,
		"needs": needs.get("needs", []),
		"stressors": needs.get("stressors", []),
		"dynamics": dyn,
		"valid": validate_combo(combo).is_empty(),
	}