extends RefCounted
## 会话组装：把 NPC 的内部状态拼成"给推理模型的前文"，并给出玩家侧选项。
##
## 前文字段（用户确认的五项 + 一项）：
##   目标 / 张力与关注点 / 病因与强度 / 防御机制（多机制叠加）/ 关系与记忆
##   / 自身状态与此前行为目标
##
## 玩家手段五族：温和 / 激进 / 蒙骗 / 针对防御机制 / 无后果试探
## 注意：**选项不预演后果**（用户明确要求），只给措辞与意图，结果由模型反馈。

const MOVE_FAMILIES := {
	"gentle": {"label": "温和", "verbs": ["安抚", "倾听", "给台阶", "提供好处"]},
	"forceful": {"label": "激进", "verbs": ["施压", "命令", "威胁", "限时"]},
	"deceive": {"label": "蒙骗", "verbs": ["隐瞒", "错误引导", "假承诺", "假证据"]},
	"defense": {"label": "针对防御", "verbs": ["戳穿", "给合理化借口", "顺着他"]},
	"probe": {"label": "试探", "verbs": ["观察", "试探", "沉默"]},
}

## 防御机制：多机制叠加。每项 weight 0..1，互不互斥。
const DEFENSES := {
	"denial": "否认",
	"rationalization": "合理化",
	"projection": "投射",
	"displacement": "转移",
	"reaction": "反向形成",
	"avoidance": "回避",
}


## 该角色当前激活的防御机制（叠加后的有效强度）
static func defense_stack(actor: Dictionary) -> Array:
	var out: Array = []
	var raw: Dictionary = actor.get("defenses", {})
	for key in raw:
		var w := clampf(float(raw[key]), 0.0, 1.0)
		if w <= 0.01:
			continue
		out.append({"id": str(key), "label": str(DEFENSES.get(str(key), key)),
			"weight": w})
	out.sort_custom(func(a, b): return float((a as Dictionary)["weight"]) > float((b as Dictionary)["weight"]))
	return out


## 五族选项。每族给 2–3 条具体措辞，玩家选的是"意图 + 措辞"，不是后果。
static func options_for(families: Array = []) -> Array:
	var want: Array = families if not families.is_empty() else MOVE_FAMILIES.keys()
	var out: Array = []
	for fam in want:
		var def: Dictionary = MOVE_FAMILIES.get(str(fam), {})
		if def.is_empty():
			continue
		var verbs: Array = []
		for v in (def["verbs"] as Array):
			verbs.append({"verb": str(v), "family": str(fam)})
		out.append({"family": str(fam), "label": str(def["label"]), "verbs": verbs})
	return out


## 前文：客观字段的原文（给模型的），不是给玩家看的
static func build_context(actor: Dictionary, relation: float = 0.0,
		memories: Array = [], ai_state: Dictionary = {}) -> Dictionary:
	var stack := defense_stack(actor)
	return {
		"id": str(actor.get("id", "")),
		"name": str(actor.get("name", "")),
		"goal": str(actor.get("goal", "维持现状")),
		"tension": str(actor.get("tension", "不想被点名")),
		"diagnosis": str(actor.get("diagnosis", "未诊断")),
		"severity": clampf(float(actor.get("severity", 0.5)), 0.0, 1.0),
		"defenses": stack,
		"relation": clampf(relation, -1.0, 1.0),
		"memories": memories.slice(0, 5),
		"self_state": {
			"fatigue": int(ai_state.get("fatigue", 0)),
			"trust": int(ai_state.get("trust", 0)),
			"sick": bool(ai_state.get("sick", false)),
			"anger": int(ai_state.get("anger", 0)),
		},
		"prior_goal": str(ai_state.get("last_goal", "")),
	}


## 把结构化的前文写成**人物卡**，专门给生成模型看（不是给打分器看）。
##
## 为什么不用标签行：模型读到 defence: denial:0.72 不会"变成"一个在否认的人，
## 它更可能把 instruction 那一行当成要复述的内容（实测 0.5B 真的这么干）。
## 为什么不用整段小传：每行都是完整句子时模型会照抄（实测 1.5B 会复述人物卡）。
## 所以这里是**要点 + 三句示例 + 禁例**：示例只给语域，要点短到没法整句搬走。
static func persona_card(actor: Dictionary, ai_state: Dictionary = {},
		memories: Array = [], relation: float = 0.0,
		samples: Array = []) -> String:
	var name := str(actor.get("name", "某个人"))
	var lines: Array = ["【人物】%s，这栋封闭设施里的居民。" % name]
	# 目标由代码算（评价 → 目标），模型只负责把它说成一句话。
	# 出生时的 goal 只在没有重写过时使用，否则他说的是老目标。
	var long_goal := str(actor.get("goal", ""))
	var goal := str(actor.get("goal_current", ""))
	if goal == "":
		goal = long_goal
	if goal != "":
		lines.append("【最在意】%s" % goal)
	if long_goal != "" and goal != "" and goal != long_goal:
		# 目标被环境改写过：让他自己说出来，玩家才看得见变化
		lines.append("【他刚改了主意】以前想的是「%s」，现在先想「%s」" % [long_goal, goal])
	var tension := str(actor.get("tension", ""))
	if tension != "":
		lines.append("【怕的是】%s" % tension)
	var stack := defense_stack(actor)
	var def_names: Array = []
	for d in stack:
		def_names.append(str((d as Dictionary).get("label", "")))
	if not def_names.is_empty():
		# 不写权重，权重对生成没用，只会变成可复述的噪声
		lines.append("【他惯用的说法】%s" % "、".join(def_names))
	var v := voice_hint(actor)
	if v != "":
		lines.append("【怎么说话】%s" % v)
	var state_bits: Array = []
	if int(ai_state.get("fatigue", 0)) >= 60:
		state_bits.append("很累")
	if int(ai_state.get("anger", 0)) >= 50:
		state_bits.append("火气压不住")
	if bool(ai_state.get("sick", false)):
		state_bits.append("身上不舒服")
	if state_bits.is_empty():
		state_bits.append("还撑得住")
	lines.append("【此刻】%s" % " · ".join(state_bits))
	lines.append("【对管理者】%s" % trust_phrase(relation))
	if not memories.is_empty():
		var take: Array = []
		for i in range(mini(2, memories.size())):
			take.append(str(memories[i]))
		lines.append("【记得】%s" % "；".join(take))
	lines.append("【不能说】诊断名称、心理学术语、旁白、解释、「对不起我刚才」这类话")
	if not samples.is_empty():
		var quoted: Array = []
		for i in range(mini(3, samples.size())):
			quoted.append("「%s」" % str(samples[i]))
		lines.append("【他说话的样子，例】%s" % " / ".join(quoted))
	lines.append("只写他会说出口的那一句，二十字以内，不要引号。")
	return "\n".join(lines)


static func trust_phrase(relation: float) -> String:
	if relation >= 0.6:
		return "还算信得过他"
	if relation >= 0.3:
		return "不太确定他要什么"
	if relation >= 0.0:
		return "防着他"
	return "很怕他"


## 语域提示：从诊断簇推一句"他说话的样子"。没有就留空，不硬编。
static func voice_hint(actor: Dictionary) -> String:
	var dx := str(actor.get("diagnosis", ""))
	var table := {
		"社交回避": "话说得很轻，先绕一句才落到重点；被逼急了就换成「都行」「随便」",
		"过度警觉": "句子短，爱反问；具体时间地点记得很准，别的都说记不清",
		"依恋焦虑": "话多，常替别人解释；越着急越说「没事」，最后才说真话",
		"情感麻木": "几乎不用问句，回答常只有几个字；久不说话之后才补一句长的",
		"反社会": "语气平，不带情绪；问句比陈述多",
		"控制需要": "喜欢把话说成规矩，句子整齐，爱用「应该」",
	}
	return str(table.get(dx, ""))
static func render_prompt(ctx: Dictionary, event_text: String = "") -> String:
	var lines: Array = []
	lines.append("角色：%s（%s）" % [str(ctx.get("name", "")), str(ctx.get("id", ""))])
	lines.append("主要目的：%s" % str(ctx.get("goal", "")))
	lines.append("张力与关注点：%s" % str(ctx.get("tension", "")))
	lines.append("诊断：%s，强度 %.2f" % [str(ctx.get("diagnosis", "")),
		float(ctx.get("severity", 0.0))])
	var ds: Array = ctx.get("defenses", [])
	if ds.is_empty():
		lines.append("防御机制：无明显激活")
	else:
		var parts: Array = []
		for d in ds:
			var dd: Dictionary = d
			parts.append("%s(%.2f)" % [str(dd["label"]), float(dd["weight"])])
		lines.append("防御机制（叠加）：%s" % ", ".join(parts))
	lines.append("与管理者关系：%.2f" % float(ctx.get("relation", 0.0)))
	var st: Dictionary = ctx.get("self_state", {})
	lines.append("自身状态：疲劳 %d / 信任 %d / 愤怒 %d%s" % [
		int(st.get("fatigue", 0)), int(st.get("trust", 0)), int(st.get("anger", 0)),
		" / 带病" if bool(st.get("sick", false)) else ""])
	var pg := str(ctx.get("prior_goal", ""))
	if pg != "":
		lines.append("此前行为目标：%s" % pg)
	var mems: Array = ctx.get("memories", [])
	if not mems.is_empty():
		lines.append("最近记忆：")
		for m in mems:
			lines.append("  - %s" % str(m))
	if event_text != "":
		lines.append("当前事件：%s" % event_text)
	return "\n".join(lines)


## 玩家的一个手段对"叠加防御"的作用：返回每层防御的削弱/绕过/加固量与净效果。
## 只算机制，不写台词——台词交给模型。
static func apply_move(move_family: String, verb: String, stack: Array) -> Dictionary:
	var per: Array = []
	var net := 0.0
	for d in stack:
		var dd: Dictionary = d
		var w := float(dd["weight"])
		var delta := 0.0
		match move_family:
			"defense":
				# 针对防御：戳穿削弱、给借口加固、顺着他绕开
				match verb:
					"戳穿":
						delta = -0.35 * w
					"给合理化借口":
						delta = 0.25 * w
					_:
						delta = -0.10 * w
			"gentle":
				delta = -0.08 * w
			"forceful":
				# 强压会让防御更硬
				delta = 0.30 * w
			"deceive":
				delta = -0.05 * w
			_:
				delta = 0.0
		per.append({"id": str(dd["id"]), "before": w,
			"after": clampf(w + delta, 0.0, 1.0), "delta": delta})
		net += delta
	return {"family": move_family, "verb": verb, "per_defense": per,
		"net_delta": net, "family_known": MOVE_FAMILIES.has(move_family)}
