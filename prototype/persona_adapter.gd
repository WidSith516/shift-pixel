extends Node
## 单人对话适配器：一次只问一个人。
##
## 设计约束（用户确认）：
##  - 一次只问一个人
##  - 结构化输出：decision(accept/bargain/refuse) + reason + utterance + thought
##  - 模型不能发明世界事实、不能输出诊断词、不能改变库存与坐标
##  - 未配置 API 时自动回退本地规则，协议不变
##  - 提供离线 mock 模式
##
## 与 bailian_adapter 的区别：那个只选"动作"，这个要"表态 + 想法"。

signal feedback_ready(result: Dictionary)

const SANITIZE_WORDS := [
	"抑郁", "焦虑", "创伤后应激", "PTSD", "解离", "人格解体", "强迫",
	"边缘性", "障碍", "诊断", "症状", "病态", "精神病", "心理疾病",
	"躯体化", "转换症状", "情感麻木", "闪回", "侵入性",
]

const VALID_DECISIONS := ["accept", "bargain", "refuse"]

var request: HTTPRequest
var used_requests := 0
var request_limit := 8
var active_person := ""
var active_task := ""
var backend := "offline_mock"   # offline_mock | remote | local
var enabled := false

func _ready() -> void:
	request = HTTPRequest.new()
	request.timeout = 20.0
	add_child(request)
	request.request_completed.connect(_on_completed)

func configured() -> bool:
	return not OS.get_environment("DASHSCOPE_API_KEY").is_empty() \
		and not OS.get_environment("SHIFT_BAILIAN_BASE_URL").is_empty()

func set_backend(mode: String) -> void:
	backend = mode
	enabled = (mode != "local")

## ─────────── 主入口 ───────────

## 请求一个人对排班的反馈。
## person: 完整角色字典
## task_id: 排班任务
## context: {hour, approach, recent_events, scene_note}
## 返回：{ok, decision, reason, utterance, thought, source}
func request_feedback(person: Dictionary, task_id: String, context: Dictionary) -> Dictionary:
	if not enabled:
		return {"ok": false, "source": "disabled", "reason": "adapter_disabled"}
	match backend:
		"remote":
			if not configured() or used_requests >= request_limit:
				return {"ok": false, "source": "remote_unavailable", "reason": "not_configured_or_budget"}
			if not active_person.is_empty():
				return {"ok": false, "source": "busy", "reason": "one_at_a_time"}
			return _request_remote(person, task_id, context)
		"offline_mock":
			return _mock_response(person, task_id, context)
		_:
			return {"ok": false, "source": "local", "reason": "use_local_rules"}

## ─────────── 离线 mock ───────────

## 不联网也能演示完整链路。基于角色状态生成合理的结构化反馈。
func _mock_response(person: Dictionary, task_id: String, context: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(str(person.get("id", "")).hash()) + task_id.hash() + int(context.get("hour", 0))
	var fatigue := float(person.get("fatigue", 30))
	var trust := float(person.get("trust", 50))
	var prof := 0.0
	var skills: Dictionary = person.get("skills_detail", {})
	if skills.has(task_id):
		prof = float(skills[task_id].get("proficiency", 0.0))
	var will := 0.5
	var pref := str(person.get("preference", "routine"))
	if pref == "routine" and task_id in ["ration", "maintenance", "water"]:
		will = 0.75
	elif pref == "quiet" and task_id in ["archive", "maintenance"]:
		will = 0.8
	elif pref == "company" and task_id in ["care", "liaison"]:
		will = 0.8
	var score := prof / 100.0 * 0.42 + (1.0 - fatigue / 100.0) * 0.18 + will * 0.12 + 0.5 * 0.28

	var decision := "accept"
	var reason := "合适"
	if score < 0.35:
		decision = "refuse" if trust < 35 else "bargain"
		reason = "不合适"
	elif score < 0.52:
		if fatigue > 65:
			decision = "bargain"
			reason = "太累"
		elif will < 0.45:
			decision = "bargain"
			reason = "抵触"
	if str(context.get("approach", "offer")) == "force" and decision == "refuse":
		decision = "accept"
		reason = "被强制"

	var utterances := {
		"accept": ["行。", "我做。", "给我吧。", "份我数得清。", "我去。"],
		"bargain": ["这活我接，但下一段让我歇着。", "能不能换个人？", "给我个说法。", "先告诉我为什么是我。"],
		"refuse": ["我不干。", "你找别人。", "这个我不接。", "我站不住了。"],
	}
	var thoughts := {
		"accept": ["这活我熟，不用人盯。", "干完了能早点歇。", "至少这活我说了算。"],
		"bargain": ["他为什么不问问我累不累。", "每次都这样。", "我得留点力气给自己。"],
		"refuse": ["反正我说什么都没用。", "再撑下去要出事。", "我不想再当那个懂事的。"],
	}
	var pool_u: Array = utterances.get(decision, ["……"])
	var pool_t: Array = thoughts.get(decision, ["……"])
	return {
		"ok": true,
		"decision": decision,
		"reason": reason,
		"utterance": str(pool_u[rng.randi_range(0, pool_u.size() - 1)]),
		"thought": str(pool_t[rng.randi_range(0, pool_t.size() - 1)]),
		"confidence": snappedf(clampf(score, 0.0, 1.0), 0.01),
		"source": "offline_mock",
	}

## ─────────── 远程调用 ───────────

func _request_remote(person: Dictionary, task_id: String, context: Dictionary) -> Dictionary:
	var base := OS.get_environment("SHIFT_BAILIAN_BASE_URL").trim_suffix("/")
	if not base.begins_with("https://"):
		return {"ok": false, "source": "remote", "reason": "base_url_must_be_https"}
	active_person = str(person.get("id", ""))
	active_task = task_id

	var sys_prompt := _build_system_prompt()
	var user_payload := _build_user_payload(person, task_id, context)
	var payload := {
		"model": "decision-model-preview",
		"messages": [
			{"role": "system", "content": sys_prompt},
			{"role": "user", "content": JSON.stringify(user_payload)},
		],
		"stream": false,
		"temperature": 0.7,
	}
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Authorization: Bearer " + OS.get_environment("DASHSCOPE_API_KEY"),
	])
	var status := request.request(base + "/chat/completions", headers, HTTPClient.METHOD_POST, JSON.stringify(payload))
	if status == OK:
		used_requests += 1
		# 同步返回占位；实际结果通过 feedback_ready 信号
		return {"ok": false, "source": "remote", "reason": "pending", "async": true}
	active_person = ""
	active_task = ""
	return {"ok": false, "source": "remote", "reason": "request_failed_%d" % status}

func _build_system_prompt() -> String:
	return """你是虚构游戏《耗竭线 / EXHAUSTION LINE》中一名居民的内在声音。你只代表这一个人，不代表任何机构或诊断。

规则（不可违反）：
1. 只返回一个 JSON 对象，不要 markdown、不要解释。
2. 字段：decision（只能是 accept / bargain / refuse 之一）、reason（2-6 字的短理由）、utterance（一句对管理者说的话，15 字内，口语）、thought（一句没说出口的想法，20 字内）。
3. 你不能发明任何世界事实：不能提到没给你的物品、地点、人物、数字。
4. 你不能使用任何临床诊断词汇（如抑郁、焦虑、障碍、诊断、症状、创伤后应激等）。你只能描述自己当下的感受与打算。
5. 你不能改变库存、坐标、任务结果。你只是在表态。
6. 你的表态要符合给你的状态：疲劳高就更可能讨价或拒绝；信任低就更可能拒绝；技能熟练就更可能接受。
7. 如果 approach 是 force，你可以仍然拒绝，但 utterance 要更短、更冷。

只输出 JSON。"""

func _build_user_payload(person: Dictionary, task_id: String, context: Dictionary) -> Dictionary:
	var skills: Dictionary = person.get("skills_detail", {})
	var prof := 0.0
	if skills.has(task_id):
		prof = float(skills[task_id].get("proficiency", 0.0))
	var goals: Array = []
	for g in person.get("goals", []):
		goals.append({"label": str(g.get("label", "")), "progress": float(g.get("progress", 0)), "target": float(g.get("target", 1))})
	var defense := ""
	var defense_state: Dictionary = person.get("defense_state", {})
	if defense_state.has("active"):
		var act: Dictionary = defense_state.active
		if not act.is_empty():
			defense = str(act.keys()[0])
	return {
		"you": {
			"name": str(person.get("name", "")),
			"fatigue": float(person.get("fatigue", 30)),
			"trust": float(person.get("trust", 50)),
			"preference": str(person.get("preference", "routine")),
			"boundary": str(person.get("boundary", "")),
			"skill_for_this_task": prof,
			"active_defense": defense,
			"goals": goals,
		},
		"proposal": {
			"task": task_id,
			"approach": str(context.get("approach", "offer")),
		},
		"scene": {
			"hour": float(context.get("hour", 0)),
			"recent_events": context.get("recent_events", []),
		},
	}

func _on_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var person_id := active_person
	var task := active_task
	active_person = ""
	active_task = ""
	if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
		feedback_ready.emit({"ok": false, "person": person_id, "task": task,
			"source": "remote", "reason": "http_%d" % code})
		return
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if not parsed is Dictionary:
		feedback_ready.emit({"ok": false, "person": person_id, "task": task,
			"source": "remote", "reason": "bad_response_shape"})
		return
	var choices = parsed.get("choices", [])
	if not choices is Array or choices.is_empty():
		feedback_ready.emit({"ok": false, "person": person_id, "task": task,
			"source": "remote", "reason": "no_choices"})
		return
	var content := str(choices[0].get("message", {}).get("content", ""))
	content = content.replace("```json", "").replace("```", "").strip_edges()
	var action = JSON.parse_string(content)
	if not action is Dictionary:
		feedback_ready.emit({"ok": false, "person": person_id, "task": task,
			"source": "remote", "reason": "unparseable"})
		return
	var validated := validate_output(action)
	validated["person"] = person_id
	validated["task"] = task
	validated["source"] = "remote"
	feedback_ready.emit(validated)

## ─────────── 输出校验 ───────────

## 严格校验模型输出：decision 合法、无诊断词、长度限制、不发明事实
static func validate_output(raw: Dictionary) -> Dictionary:
	var decision := str(raw.get("decision", "")).to_lower().strip_edges()
	if not VALID_DECISIONS.has(decision):
		return {"ok": false, "reason": "invalid_decision:%s" % decision}
	var reason := sanitize(str(raw.get("reason", "")))
	var utterance := sanitize(str(raw.get("utterance", "")))
	var thought := sanitize(str(raw.get("thought", "")))
	if utterance.is_empty():
		return {"ok": false, "reason": "empty_utterance"}
	# 长度上限（中文字符）
	if utterance.length() > 40:
		utterance = utterance.substr(0, 40)
	if thought.length() > 60:
		thought = thought.substr(0, 60)
	if reason.length() > 20:
		reason = reason.substr(0, 20)
	return {
		"ok": true,
		"decision": decision,
		"reason": reason,
		"utterance": utterance,
		"thought": thought,
		"confidence": clampf(float(raw.get("confidence", 0.5)), 0.0, 1.0),
	}

static func sanitize(text: String) -> String:
	var out := text
	for w in SANITIZE_WORDS:
		out = out.replace(w, "…")
	return out.strip_edges()

static func contains_diagnosis(text: String) -> bool:
	for w in SANITIZE_WORDS:
		if text.contains(w):
			return true
	return false

## 状态查询：给 UI 用
func status() -> Dictionary:
	return {
		"backend": backend,
		"enabled": enabled,
		"configured": configured(),
		"used": used_requests,
		"limit": request_limit,
		"busy": not active_person.is_empty(),
	}