extends RefCounted
## 游戏感：行动反馈层。
##
## 设计依据（用户确认）：先做「有反馈的行动」——
## 安排任务时人真的走过去、有等待与路径；完成时有明确反馈；短缺时画面有可感知的变化。
##
## 这里只产生**反馈事件**（给 UI 播），不含渲染细节。UI 拿事件做：
##   - 人物高亮 / 短暂位移
##   - 进度条或等待提示
##   - 完成/失败的短句与颜色
##   - 短缺时的屏幕边缘脉冲

## 反馈类型
const KIND_MOVE := "move"          # 人开始走向某处
const KIND_WAIT := "wait"          # 到了但在等（门/队列/工具）
const KIND_WORK := "work"          # 正在做
const KIND_DONE := "done"          # 做完了
const KIND_FAIL := "fail"          # 没做成
const KIND_SHORTAGE := "shortage"  # 短缺冲击
const KIND_REFUSE := "refuse"      # 拒绝排班

## 一次任务的完整反馈脚本（按时间排序）
## 返回 [{at: 秒, kind, person_id, text, color_key, position}]
static func task_script(person: Dictionary, task_id: String, position: Vector2,
		duration: float, outcome: String, reason: String = "") -> Array:
	var pid := str(person.get("id", ""))
	var name := str(person.get("name", ""))
	var out: Array = []

	# ① 起身走向岗位：0.0s
	out.append({
		"at": 0.0, "kind": KIND_MOVE, "person_id": pid,
		"text": "%s 走向%s" % [name, _place_name(task_id)],
		"color_key": "muted", "position": [position.x, position.y],
	})

	# ② 到达后可能等待：0.12 × duration
	if outcome != "blocked":
		out.append({
			"at": duration * 0.12, "kind": KIND_WAIT, "person_id": pid,
			"text": "%s 在等%s" % [name, _wait_reason(task_id)],
			"color_key": "dim", "position": [position.x, position.y],
		})

	# ③ 工作中：0.25 × duration
	if outcome in ["completed", "partial"]:
		out.append({
			"at": duration * 0.25, "kind": KIND_WORK, "person_id": pid,
			"text": "%s 在%s" % [name, _work_verb(task_id)],
			"color_key": "accent", "position": [position.x, position.y],
		})

	# ④ 结束：done / fail
	if outcome == "completed":
		out.append({
			"at": duration, "kind": KIND_DONE, "person_id": pid,
			"text": "%s 干完了" % name,
			"color_key": "accent", "position": [position.x, position.y],
		})
	elif outcome == "partial":
		out.append({
			"at": duration, "kind": KIND_FAIL, "person_id": pid,
			"text": "%s 只做了一半" % name,
			"color_key": "amber", "position": [position.x, position.y],
		})
	else:
		out.append({
			"at": duration, "kind": KIND_FAIL, "person_id": pid,
			"text": "%s 没能做成%s" % [name, ("：" + reason) if reason != "" else ""],
			"color_key": "bad", "position": [position.x, position.y],
		})
	return out

## 短缺冲击：给屏幕用
static func shortage_pulse(kind: String, shortfall: int) -> Dictionary:
	var labels := {"food": "吃的", "water": "水", "filter": "滤材", "parts": "零件", "tool": "工具"}
	return {
		"at": 0.0,
		"kind": KIND_SHORTAGE,
		"resource": kind,
		"label": str(labels.get(kind, kind)),
		"shortfall": shortfall,
		"intensity": clampf(float(shortfall) / 4.0, 0.15, 1.0),
		"text": "%s 不够了（差 %d）" % [str(labels.get(kind, kind)), shortfall],
		"color_key": "bad",
	}

## 排班被拒绝：给 UI 用
static func refuse_pulse(name: String, utterance: String) -> Dictionary:
	return {
		"at": 0.0,
		"kind": KIND_REFUSE,
		"text": "%s：%s" % [name, utterance],
		"color_key": "amber",
		"intensity": 0.6,
	}

static func _place_name(task_id: String) -> String:
	var names := {
		"ration": "配给台", "water": "净水间", "maintenance": "维护间",
		"archive": "档案室", "care": "照料区", "liaison": "通讯角", "rest": "休息区",
	}
	return str(names.get(task_id, "岗位"))

static func _wait_reason(task_id: String) -> String:
	var reasons := {
		"ration": "前面的人签收", "water": "滤材", "maintenance": "工具",
		"archive": "档案柜的钥匙", "care": "对方愿不愿见", "liaison": "线路", "rest": "",
	}
	var r := str(reasons.get(task_id, ""))
	return r if r != "" else "一会儿"

static func _work_verb(task_id: String) -> String:
	var verbs := {
		"ration": "分", "water": "看水", "maintenance": "拆东西",
		"archive": "记", "care": "陪着", "liaison": "说话", "rest": "歇着",
	}
	return str(verbs.get(task_id, "干活"))

## 汇总一段的所有反馈，按时间排序
static func segment_feedback(roster: Array, schedule: Dictionary, outcomes: Dictionary,
		positions: Dictionary, duration: float) -> Array:
	var all: Array = []
	for p in roster:
		var pid := str(p.id)
		if not schedule.has(pid):
			continue
		var task := str(schedule[pid].task)
		var pos: Vector2 = positions.get(pid, Vector2.ZERO)
		var oc := str(outcomes.get(pid, "completed"))
		all.append_array(task_script(p, task, pos, duration, oc))
	all.sort_custom(func(a, b): return float(a.at) < float(b.at))
	return all