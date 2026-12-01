extends RefCounted
## 角色个人目标 + 排班调度 + 反馈接口层。
##
## 设计依据（用户确认）：
##  - 角色的行为和能力有权重，可以统一后台调度
##  - NPC 可能对排班表示不满
##  - 反馈：结构化（接受/讨价/拒绝 + 理由）+ 一句表态
##  - 先做接口层 + 本地规则模拟，模型后接
##  - 一次只问一个人
##  - 精神与行为初期隐藏：只显示出勤与完成

const SKILL = preload("res://skill_system.gd")

## 目标模板：每人抽 1–2 个
const GOAL_TEMPLATES := [
	{"id": "save_rations", "kind": "stock", "label": "攒下足够的份额", "target": 12, "unit": "份"},
	{"id": "learn_skill", "kind": "skill", "label": "把手上的活练到熟手", "target": 40, "unit": "熟练度"},
	{"id": "keep_person", "kind": "relation", "label": "保住一个人不被调走", "target": 1, "unit": "人"},
	{"id": "finish_records", "kind": "task", "label": "把积压的记录补齐", "target": 6, "unit": "次"},
	{"id": "avoid_force", "kind": "dignity", "label": "这个班次不被强制执行一次", "target": 1, "unit": ""},
	{"id": "hold_shift", "kind": "survival", "label": "活着交完这一班", "target": 1, "unit": ""},
	{"id": "teach_one", "kind": "teach", "label": "教会一个人做自己的活", "target": 1, "unit": "人"},
]

## 反馈接口：可替换。默认用本地规则；接模型时换成 model_feedback.
var backend: String = "local"
## persona_adapter 实例：接模型时用；为空则走本地规则
var persona = null

func make_goals(seed_value: int, skills: Dictionary) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ 0x2f6e2b1
	var pool: Array = GOAL_TEMPLATES.duplicate(true)
	# 抽 1–2 个，不重复
	var count := 1 + rng.randi_range(0, 1)
	var out: Array = []
	for i in range(count):
		if pool.is_empty():
			break
		var idx := rng.randi_range(0, pool.size() - 1)
		var g: Dictionary = (pool[idx] as Dictionary).duplicate(true)
		pool.remove_at(idx)
		g["progress"] = 0
		g["done"] = false
		# 目标难度按 Seed 浮动 ±20%
		g["target"] = maxf(1.0, float(g.target) * rng.randf_range(0.8, 1.2))
		out.append(g)
	return out

## ─────────── 排班调度 ───────────

## 给一个人算某个任务的匹配分（0–1）
## 权重：技能 0.42 / 目标 0.20 / 疲劳 0.18 / 意愿 0.12 / 上次同类 0.08
func match_score(person: Dictionary, task_id: String, hour: float) -> Dictionary:
	var skills: Dictionary = person.get("skills_detail", {})
	var prof := 0.0
	if skills.has(task_id):
		prof = float(skills[task_id].get("proficiency", 0.0))
	var skill_component := prof / 100.0

	# 目标相关：这个任务能不能推进他的目标
	var goal_component := 0.0
	var goal_note := ""
	for g in person.get("goals", []):
		if bool(g.get("done", false)):
			continue
		var gid := str(g.get("id", ""))
		if gid == "learn_skill" and task_id == str(person.get("primary_skill", "")):
			goal_component = maxf(goal_component, 0.8)
			goal_note = str(g.label)
		elif gid == "save_rations" and task_id in ["ration", "water"]:
			goal_component = maxf(goal_component, 0.6)
			goal_note = str(g.label)
		elif gid == "finish_records" and task_id == "archive":
			goal_component = maxf(goal_component, 0.7)
			goal_note = str(g.label)
		elif gid == "hold_shift":
			goal_component = maxf(goal_component, 0.3)

	# 疲劳：越累越不适合
	var fatigue := float(person.get("fatigue", 30))
	var fatigue_component := clampf(1.0 - fatigue / 100.0, 0.0, 1.0)

	# 意愿：偏好与边界
	var pref := str(person.get("preference", "routine"))
	var will_component := 0.5
	if pref == "routine" and task_id in ["ration", "maintenance", "water"]:
		will_component = 0.75
	elif pref == "quiet" and task_id in ["archive", "maintenance"]:
		will_component = 0.8
	elif pref == "company" and task_id in ["care", "liaison"]:
		will_component = 0.8
	# 边界冲突直接压低
	var boundary := str(person.get("boundary", ""))
	if boundary.contains("公开") and task_id == "archive":
		will_component -= 0.35
	if boundary.contains("催促") and task_id == "maintenance":
		will_component -= 0.3

	# 上次同类：连着干同一件会烦
	var last := str(person.get("last_task", ""))
	var repeat_component := 0.35 if last == task_id else 0.75
	if last == "rest":
		repeat_component = 0.9

	var score := skill_component * 0.42 + goal_component * 0.20 + fatigue_component * 0.18 \
		+ will_component * 0.12 + repeat_component * 0.08
	return {
		"score": snappedf(clampf(score, 0.0, 1.0), 0.001),
		"skill": snappedf(skill_component, 0.01),
		"goal": snappedf(goal_component, 0.01),
		"goal_note": goal_note,
		"fatigue": snappedf(fatigue_component, 0.01),
		"will": snappedf(will_component, 0.01),
		"repeat": snappedf(repeat_component, 0.01),
	}

## 统一后台调度：给每个人挑最合适的任务（贪心 + 岗位容量限制）
func schedule(roster: Array, capacity: Dictionary, hour: float) -> Dictionary:
	var result := {}
	var used: Dictionary = {}
	for p in roster:
		if bool(p.get("dead", false)):
			continue
		var best_task := "rest"
		var best_score := -1.0
		var best_detail: Dictionary = {}
		for task_id in SKILL.SKILL_IDS:
			var cap := int(capacity.get(task_id, 99))
			if int(used.get(task_id, 0)) >= cap:
				continue
			var d := match_score(p, task_id, hour)
			if float(d.score) > best_score:
				best_score = float(d.score)
				best_task = task_id
				best_detail = d
		# 全都排满或分都很低：去休息
		if best_score < 0.30:
			best_task = "rest"
			best_detail = {"score": 0.5, "reason": "没有合适的活"}
		used[best_task] = int(used.get(best_task, 0)) + 1
		result[str(p.id)] = {
			"task": best_task,
			"score": best_score,
			"detail": best_detail,
		}
	return result

## ─────────── 反馈接口层 ───────────

## 本地规则模拟：不调模型，但走同一套结构化协议
## 返回 {decision, reason, utterance, confidence}
func local_feedback(person: Dictionary, task_id: String, approach: String, hour: float) -> Dictionary:
	var d := match_score(person, task_id, hour)
	var score := float(d.score)
	var fatigue := float(person.get("fatigue", 30))
	var trust := float(person.get("trust", 50))
	var skill := float(d.skill)
	var will := float(d.will)

	var decision := "accept"
	var reason := ""
	var utterance := ""

	if score >= 0.62:
		decision = "accept"
		reason = "合适"
		utterance = _accept_line(person, task_id)
	elif score >= 0.45:
		if fatigue > 65:
			decision = "bargain"
			reason = "太累"
			utterance = "这活我接，但你得让我下一段歇着。"
		elif will < 0.4:
			decision = "bargain"
			reason = "不合适"
			utterance = "能不能换个人？这活跟我犯冲。"
		else:
			decision = "accept"
			reason = "勉强"
			utterance = _accept_line(person, task_id)
	else:
		if trust < 35 or approach == "force":
			decision = "refuse"
			reason = "不愿干且不信任安排"
			utterance = "我不干。你要记就记。"
		elif fatigue > 70:
			decision = "refuse"
			reason = "身体撑不住"
			utterance = "我站不住了。"
		else:
			decision = "bargain"
			reason = "想要别的安排"
			utterance = "给我换个活，或者告诉我为什么非我不可。"

	# 强制执行会压过拒绝，但留下代价
	if approach == "force" and decision == "refuse":
		decision = "forced"
		reason = "被强制指派"
		utterance = "……行。"
	return {
		"decision": decision,
		"reason": reason,
		"utterance": utterance,
		"confidence": snappedf(score, 0.01),
		"source": "local_rule",
	}

func _accept_line(person: Dictionary, task_id: String) -> String:
	var lines := {
		"ration": ["份我数得清。", "行，我来分。"],
		"water": ["水我看着。", "我去看水。"],
		"maintenance": ["东西我来修。", "哪坏了？"],
		"archive": ["本子给我。", "我记。"],
		"care": ["我去看看他。", "有人需要人。"],
		"liaison": ["我去说。", "外面我熟。"],
	}
	var pool: Array = lines.get(task_id, ["行。"])
	var rng := RandomNumberGenerator.new()
	rng.seed = int(str(person.get("id", "")).hash()) + task_id.hash()
	return str(pool[rng.randi_range(0, pool.size() - 1)])

## 接模型时的入口（现在返回 local 结果，替换 backend 即可）
func feedback_for(person: Dictionary, task_id: String, approach: String, hour: float) -> Dictionary:
	# 优先走 persona 适配器（模型或 mock）；失败或未配置则回退本地规则。
	# 协议一致：都返回 {decision, reason, utterance, confidence, source}
	if persona != null and backend != "local":
		var ctx := {"hour": hour, "approach": approach}
		var r: Dictionary = persona.request_feedback(person, task_id, ctx)
		if bool(r.get("ok", false)):
			return {
				"decision": str(r.get("decision", "accept")),
				"reason": str(r.get("reason", "")),
				"utterance": str(r.get("utterance", "")),
				"thought": str(r.get("thought", "")),
				"confidence": float(r.get("confidence", 0.5)),
				"source": str(r.get("source", "model")),
			}
		# 失败：回退，但记录原因
		var fb: Dictionary = local_feedback(person, task_id, approach, hour)
		fb["source"] = "local_fallback"
		fb["fallback_reason"] = str(r.get("reason", ""))
		return fb
	return local_feedback(person, task_id, approach, hour)

## 批量：整班排班后逐人征询
func gather_feedback(roster: Array, schedule_result: Dictionary, approach: String, hour: float) -> Dictionary:
	var out := {}
	for p in roster:
		var pid := str(p.id)
		if not schedule_result.has(pid):
			continue
		var task := str(schedule_result[pid].task)
		out[pid] = feedback_for(p, task, approach, hour)
	return out

## 汇总：接受 / 讨价 / 拒绝 / 强制
func summarize(feedback: Dictionary) -> Dictionary:
	var counts := {"accept": 0, "bargain": 0, "refuse": 0, "forced": 0}
	for pid in feedback:
		var d := str(feedback[pid].get("decision", "accept"))
		if counts.has(d):
			counts[d] = int(counts[d]) + 1
	return counts