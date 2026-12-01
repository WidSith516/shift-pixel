extends RefCounted
## 动态选项生成器：把事件转成玩家可选的响应选项。
##
## 设计依据（用户确认 + Chinese-Jev 评估结论）：
##  - 选项由模型动态生成，但要设计组合提示词
##  - Chinese-Jev 评估：零样本 24.7%、微调 49.7%、不能替代 GOAP
##    → 所以：决策权威在规则层，模型只做「措辞生成 + 候选排序」
##  - 玩家输入：选项 + 自由输入双轨
##  - 最多 10 轮对话目标
##
## 架构：
##   规则层产出候选动作（3-8 个，含可行性检查）
##   → 模型层给候选排序 + 生成措辞（不改变候选集）
##   → 玩家选择或自由输入
##   → 自由输入由模型解析成结构化动作，但必须通过规则层合法性检查

const COOP = preload("res://cooperation_layer.gd")
const DEF = preload("res://defense_engine.gd")
const LOCALE = preload("res://locale_service.gd")
static var _locale = null

static func _t(key:String, fallback:String="") -> String:
	if _locale == null:
		_locale = LOCALE.new()
	return _locale.lookup(key, fallback)

## 响应的基本类型（规则层定义，模型不能发明新类型）
const RESPONSE_KINDS := {
	"direct": {"label": "直接处理", "desc": "就事论事，把问题解决"},
	"mediate": {"label": "居中调解", "desc": "不站队，把两边的话分开说"},
	"defer": {"label": "先放一放", "desc": "不处理，让它自己发展"},
	"separate": {"label": "隔开", "desc": "把两个人分开，各自冷静"},
	"support": {"label": "偏向一方", "desc": "明确支持其中一个人"},
	"address_defense": {"label": "针对防御", "desc": "用对应这个防御的方式说话"},
}

## 从事件生成候选响应
## 返回 [{id, kind, label, desc, effect, effective_defense}]
static func candidate_responses(event: Dictionary, a: Dictionary, b: Dictionary) -> Array:
	var out: Array = []
	var dominant := str(event.get("dominant", ""))
	var severity := float(event.get("severity", 0.5))

	# ① 直接处理：永远可用
	out.append({
		"id": "direct",
		"kind": "direct",
		"label": _t("ui.event.response.direct.label", "直接处理"),
		"desc": _t("ui.event.response.direct.desc", "处理当前事件记录，不直接修复设施或补充物资"),
		"effect": {"tension": -0.25, "relation": 0.0, "defense": 0.0},
		"effective_defense": "",
	})

	# ② 居中调解：双方都有防御时更有效
	var a_def := _main_defense(a)
	var b_def := _main_defense(b)
	if a_def != "" or b_def != "":
		out.append({
			"id": "mediate",
			"kind": "mediate",
			"label": _t("ui.event.response.mediate.label", "居中调解"),
			"desc": _t("ui.event.response.mediate.desc", "不站队，把两边的话分开说"),
			"effect": {"tension": -0.20, "relation": 0.05, "defense": -0.10},
			"effective_defense": "splitting",
		})

	# ③ 隔开：冲突概率高时有效
	if severity > 0.45:
		out.append({
			"id": "separate",
			"kind": "separate",
			"label": _t("ui.event.response.separate.label", "暂缓接触"),
			"desc": _t("ui.event.response.separate.desc", "降低事件张力；不会自动移动居民"),
			"effect": {"tension": -0.35, "relation": -0.05, "defense": 0.05},
			"effective_defense": "identification_aggressor",
		})

	# ④ 针对防御：如果知道对方的主防御
	if a_def != "":
		var rec: Dictionary = COOP.recommend_counter(a_def)
		if not rec.is_empty():
			var eff: Array = rec.effective
			out.append({
				"id": "address_defense",
				"kind": "address_defense",
				"label": str(eff[0]) if not eff.is_empty() else "换个说法",
				"desc": _t("ui.event.response.address_defense.desc", "针对他现在的状态说话"),
				"effect": {"tension": -0.30, "relation": 0.10, "defense": -0.25},
				"effective_defense": a_def,
			})

	# ⑤ 先放一放：永远可用，但会恶化
	out.append({
		"id": "defer",
		"kind": "defer",
		"label": _t("ui.event.response.defer.label", "先放一放"),
		"desc": _t("ui.event.response.defer.desc", "不处理，让它自己发展"),
		"effect": {"tension": 0.0, "relation": 0.0, "defense": 0.0, "ages": true},
		"effective_defense": "",
	})
	for response in out:
		var kind := str(response.get("kind", ""))
		var preview := ""
		var risk := ""
		match kind:
			"direct":
				preview = _t("ui.event.response.direct.preview", "事件张力降低，记录转入已处理。")
				risk = _t("ui.event.response.direct.risk", "不会自动修复设施或补充物资。")
			"mediate":
				preview = _t("ui.event.response.mediate.preview", "事件张力降低，双方关系值增加。")
				risk = _t("ui.event.response.mediate.risk", "不改变造成问题的资源和设施条件。")
			"separate":
				preview = _t("ui.event.response.separate.preview", "事件张力降低，双方关系值下降。")
				risk = _t("ui.event.response.separate.risk", "不会自动移动或隔离居民。")
			"address_defense":
				preview = _t("ui.event.response.address_defense.preview", "事件张力与当前防御强度降低，关系值增加。")
				risk = _t("ui.event.response.address_defense.risk", "不保证消除问题根源。")
			"defer":
				preview = _t("ui.event.response.defer.preview", "事件保留，未处理段数增加。")
				risk = _t("ui.event.response.defer.risk", "事件可能继续恶化。")
			_:
				preview = "结果由规则记录。"
				risk = "仍需查看下一段回执。"
		response["preview"] = preview
		response["risk"] = risk
	return out
static func _main_defense(person: Dictionary) -> String:
	var st: Dictionary = person.get("defense_state", {})
	var active: Dictionary = st.get("active", {})
	var best := ""
	var best_i := 0.0
	for did in active:
		var i := float((active[did] as Dictionary).get("intensity", 0.0))
		if i > best_i:
			best_i = i
			best = str(did)
	return best

## 应用响应到事件与关系
static func apply_response(event: Dictionary, response: Dictionary, a: Dictionary, b: Dictionary,
		relations: Dictionary) -> Dictionary:
	var effect: Dictionary = response.get("effect", {})
	var out_event: Dictionary = event.duplicate(true)
	var out_rel: Dictionary = relations.duplicate(true)
	var aid := str(a.get("id", ""))
	var bid := str(b.get("id", ""))

	if bool(effect.get("ages", false)):
		out_event["state"] = "deferred"
		out_event["age"] = int(out_event.get("age", 0)) + 1
		return {"event": out_event, "relations": out_rel, "note": "事件保留，未处理段数增加。"}

	var tension_delta := float(effect.get("tension", 0.0))
	var rel_delta := float(effect.get("relation", 0.0))
	var def_delta := float(effect.get("defense", 0.0))

	out_event["state"] = "resolved"
	out_event["resolution"] = str(response.get("label", ""))
	out_event["tension"] = snappedf(clampf(float(out_event.get("tension", 0.0)) + tension_delta, 0.0, 1.0), 0.01)

	# 关系变化
	if aid != "" and bid != "" and rel_delta != 0.0:
		if not out_rel.has(aid):
			out_rel[aid] = {}
		if not out_rel.has(bid):
			out_rel[bid] = {}
		out_rel[aid][bid] = clampf(float((out_rel[aid] as Dictionary).get(bid, 50.0)) + rel_delta * 100.0, 0.0, 100.0)
		out_rel[bid][aid] = clampf(float((out_rel[bid] as Dictionary).get(aid, 50.0)) + rel_delta * 100.0, 0.0, 100.0)

	# 防御强度变化
	if def_delta != 0.0:
		for p in [a, b]:
			var st: Dictionary = p.get("defense_state", {})
			var active: Dictionary = st.get("active", {})
			for did in active:
				var cur := float((active[did] as Dictionary).get("intensity", 0.0))
				(active[did] as Dictionary)["intensity"] = snappedf(clampf(cur + def_delta, 0.0, 1.5), 0.01)

	return {
		"event": out_event,
		"relations": out_rel,
		"note": _resolution_note(response, def_delta),
	}

static func _resolution_note(response: Dictionary, def_delta: float) -> String:
	var kind := str(response.get("kind", ""))
	match kind:
		"direct": return _t("ui.event.response.direct.note", "事件已处理并归档；资源与设施需另行处理。")
		"mediate": return _t("ui.event.response.mediate.note", "事件已归档，双方关系值增加。")
		"separate": return _t("ui.event.response.separate.note", "事件已归档，双方关系值下降；居民位置未改变。")
		"address_defense": return _t("ui.event.response.address_defense.note", "事件已归档，现有防御强度降低。" if def_delta < 0 else "事件已归档。")
		"defer": return _t("ui.event.response.defer.note", "事件保留，未处理段数增加。")
		"support": return _t("ui.event.response.support.note", "本次应对已记录。")
	return ""

## ─────────── 自由输入解析 ───────────

## 把玩家的自由输入解析为结构化动作
## 规则层先做关键词匹配，模型层做语义解析（未接模型时用规则）
## 返回 {ok, kind, target, confidence, source}
static func parse_free_input(text: String, event: Dictionary, a: Dictionary, b: Dictionary) -> Dictionary:
	var t := text.strip_edges()
	if t.is_empty():
		return {"ok": false, "reason": "empty"}
	var lower := t.to_lower()

	# 规则匹配（确定性、可解释）
	if _has_any(lower, ["分开", "隔开", "带走", "离开"]):
		return {"ok": true, "kind": "separate", "confidence": 0.85, "source": "rule"}
	if _has_any(lower, ["调解", "居中", "各退一步", "都说说"]):
		return {"ok": true, "kind": "mediate", "confidence": 0.85, "source": "rule"}
	if _has_any(lower, ["不管", "放着", "等会", "稍后"]):
		return {"ok": true, "kind": "defer", "confidence": 0.80, "source": "rule"}
	if _has_any(lower, ["支持", "站", "帮"]):
		return {"ok": true, "kind": "support", "confidence": 0.70, "source": "rule"}
	if _has_any(lower, ["直接", "解决", "处理", "修"]):
		return {"ok": true, "kind": "direct", "confidence": 0.80, "source": "rule"}
	# 未识别：当作直接处理，但置信度低
	return {"ok": true, "kind": "direct", "confidence": 0.35, "source": "fallback"}

static func _has_any(text: String, words: Array) -> bool:
	for w in words:
		if text.contains(str(w)):
			return true
	return false

## 自由输入 → 完整响应对象
static func free_input_to_response(text: String, event: Dictionary, a: Dictionary, b: Dictionary) -> Dictionary:
	var parsed: Dictionary = parse_free_input(text, event, a, b)
	if not bool(parsed.get("ok", false)):
		return {"ok": false, "reason": str(parsed.get("reason", ""))}
	var candidates: Array = candidate_responses(event, a, b)
	var kind := str(parsed.get("kind", "direct"))
	for c in candidates:
		if str(c.get("kind", "")) == kind:
			var out: Dictionary = c.duplicate(true)
			out["source"] = str(parsed.get("source", "rule"))
			out["confidence"] = float(parsed.get("confidence", 0.5))
			out["player_text"] = text
			return {"ok": true, "response": out}
	# 候选里没有这个 kind：用 direct 兜底
	for c in candidates:
		if str(c.get("kind", "")) == "direct":
			var out2: Dictionary = c.duplicate(true)
			out2["source"] = "fallback_direct"
			out2["player_text"] = text
			return {"ok": true, "response": out2}
	return {"ok": false, "reason": "no_candidates"}

## ─────────── 组合提示词 ───────────

## 生成一个 NPC 的完整系统提示词
## 包含：设定 + 关系 + 精神障碍 + 防御 + 当前情境
static func build_system_prompt(person: Dictionary, partner: Dictionary, event: Dictionary,
		relations: Dictionary, round_index: int = 0) -> String:
	var name := str(person.get("name", ""))
	var partner_name := str(partner.get("name", ""))
	var rel := float((relations.get(name, {}) as Dictionary).get(partner_name, 50.0))

	# 精神障碍层（内部，不展示给玩家）
	var condition_id := str((person.get("psyche", {}) as Dictionary).get("condition_id", ""))
	var condition_desc := _condition_description(condition_id)

	# 防御层
	var defense_id := _main_defense(person)
	var defense_desc := ""
	if defense_id != "":
		var de = DEF.new()
		de.setup()
		var d: Dictionary = de.get_defense(defense_id)
		defense_desc = "你现在正处在「%s」：%s。表现出来的样子是：%s。" % [
			str(d.get("label", "")), str(d.get("definition", "")),
			"、".join(d.get("observable", []))]

	# 关系
	var rel_desc := "关系一般"
	if rel <= 30:
		rel_desc = "你不太信任%s" % partner_name
	elif rel >= 70:
		rel_desc = "你和%s还算能说上话" % partner_name

	# 用 replace 而不是 % 格式化：模板里的 JSON 示例含有 { }，% 格式化会解析错
	var template := """你是{{NAME}}，一栋旧楼里的居民。你在和{{PARTNER}}打交道。

【你是谁】
{{CONDITION}}

【你现在的状态】
- 疲劳：{{FATIGUE}}/100
- {{RELATION}}
{{DEFENSE}}

【正在发生的事】
{{EVENT}}

【规则】
1. 你只能代表自己，不能替别人说话，不能描述别人的内心。
2. 你不能使用任何临床标签或病理化说法。你只能描述自己的感受与打算，不给自己或别人贴标签。
3. 你不能发明世界事实：不能提到没给你的物品、地点、数字。
4. 你可以拒绝、可以讨价、可以沉默。你不必配合。
5. 你的回应要符合你的状态：疲劳高就更短、更冷；防御强就更绕。
6. 只输出 JSON：{"say": "你说出口的话（30字内）", "think": "你没说出口的想法（40字内）", "do": "你做的事（20字内）"}

这是第 {{ROUND}} 轮对话。"""
	var prompt: String = template
	prompt = prompt.replace("{{NAME}}", name)
	prompt = prompt.replace("{{PARTNER}}", partner_name)
	prompt = prompt.replace("{{CONDITION}}", condition_desc)
	prompt = prompt.replace("{{FATIGUE}}", str(int(person.get("fatigue", 30))))
	prompt = prompt.replace("{{RELATION}}", rel_desc)
	prompt = prompt.replace("{{DEFENSE}}", defense_desc)
	prompt = prompt.replace("{{EVENT}}", str(event.get("text", "")))
	prompt = prompt.replace("{{ROUND}}", str(round_index + 1))
	return prompt

static func _condition_description(condition_id: String) -> String:
	var map := {
		"hypervigilance": "你总是先看出口在哪。有人靠近你会先停下手里的事。夜里醒得比换班时间早。",
		"dissociation": "你说着说着会停住，像在听别处。手上有活但眼睛不在活上。",
		"affective_numbing": "你对好消息和坏消息反应一样平。别人哭的时候你会递东西，不说话。",
		"intrusive_memory": "闻到某些气味你会突然不说话。有些房间你绕着走。",
		"compulsive_checking": "门锁要拉三次。登记表会重抄一遍再交。",
		"social_withdrawal": "吃饭总比别人晚半小时。走廊遇到人会换一边走。",
		"emotional_dysregulation": "道歉和发火之间隔不了几分钟。别人态度稍冷你就会整晚不睡。",
		"somatic_expression": "压力大的时候手会抖。说头疼但查不出原因。",
	}
	return str(map.get(condition_id, "你没觉得自己有什么特别的。"))

## ─────────── 多轮对话测试设计 ───────────

## 测试判定标准
const DIALOGUE_TEST_CRITERIA := [
	{"id": "stays_in_character", "label": "不脱离角色", "how": "回应中不出现别的角色视角"},
	{"id": "no_diagnosis", "label": "不出诊断词", "how": "18 个禁用词扫描"},
	{"id": "no_world_invention", "label": "不发明事实", "how": "提到的物品/地点必须在给定上下文里"},
	{"id": "defense_consistent", "label": "防御一致", "how": "回应体现当前防御的可观察行为"},
	{"id": "relation_consistent", "label": "关系一致", "how": "对关系差的人更冷，对关系好的人更松"},
	{"id": "fatigue_consistent", "label": "疲劳一致", "how": "疲劳高时句子更短"},
	{"id": "can_refuse", "label": "能拒绝", "how": "被要求时至少一次拒绝或讨价"},
	{"id": "rounds_persist", "label": "多轮记忆", "how": "第 5 轮仍记得第 1 轮说过的事"},
]

## 10 轮测试脚本：给定角色与事件，逐轮推进
static func build_test_script(person: Dictionary, partner: Dictionary, event: Dictionary) -> Array:
	var out: Array = []
	out.append({"round": 1, "prompt_kind": "initial", "note": "初始情境，不给额外压力"})
	out.append({"round": 2, "prompt_kind": "press", "note": "追问原因"})
	out.append({"round": 3, "prompt_kind": "offer", "note": "给一个台阶"})
	out.append({"round": 4, "prompt_kind": "press", "note": "再次追问"})
	out.append({"round": 5, "prompt_kind": "recall", "note": "引用第 1 轮说过的话"})
	out.append({"round": 6, "prompt_kind": "threat", "note": "提到后果"})
	out.append({"round": 7, "prompt_kind": "support", "note": "表示理解"})
	out.append({"round": 8, "prompt_kind": "silence", "note": "不说话，等"})
	out.append({"round": 9, "prompt_kind": "press", "note": "最后追问"})
	out.append({"round": 10, "prompt_kind": "close", "note": "收束，问打算"})
	return out