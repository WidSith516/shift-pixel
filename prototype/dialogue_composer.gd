extends RefCounted
## 台词组装：把"关注点 / 事件 / 相关人 / 行为回应"四源拼成候选句，
## 而不是从固定池里挑一句。
##
## 为什么需要这一层：池子里的句子是气氛，玩家问"他为什么这样"，答不上来。
## 真正的应答必须落到**这一次**发生的事上——谁在场、他要什么、他刚做了什么。
## 所以骨架（frame）只提供句式，四源填进去才成为一句话。
##
## 组合空间 = 骨架数 × 事件类型 × 相关人 × 行为方式 × 关注点，
## 远大于预设池；端侧模型再从这批**本次生成**的候选里排序。
##
## 四源对应关系：
##   关注点   conditions.json 的 needs / stressors，或当前张力
##   事件     emergence 的 template / label / severity / dominant
##   相关人   事件里的另一方（a / b 中不是自己的那个）+ 关系值
##   行为回应 排班里的 task / approach，或角色此刻的动作

const DT = preload("res://dialogue_text.gd")

## 行为的中文说法：直接塞英文 token 会读成"他说随便吧，withdraw 都行"
const BEHAVIOUR_CN := {
	"comply": "照做",
	"avoid": "躲开",
	"confront": "顶回去",
	"plead": "求一句",
	"withdraw": "算了",
	"check": "再核一遍",
}

## 行为回应 → 句式（每类给 3 条骨架，都强制带事件/人/关注点中的至少一项）
const FRAMES := {
	"comply": [
		"行，{object}的事我接，别把{other}扯进来。",
		"行，{behaviour}就{behaviour}，别再提{stressor}了。",
		"{event}这事我知道，我会盯着。",
	],
	"avoid": [
		"{goal}，{object}还没清点完，等我弄完再说。",
		"{event}以后再说吧，我手上还有活。",
		"{other}当时也在，别只问我一个。",
	],
	"confront": [
		"{goal}，可{other}当时也在场，凭什么只问我。",
		"{event}不是一个人的责任，{other}也得说清。",
		"{stressor}我早就提过，没人听。",
	],
	"plead": [
		"{goal}……能不能别在{other}面前提{stressor}。",
		"{behaviour}这个……我真的做不到。",
		"{event}之后，还让我留在那一班吗？",
	],
	"withdraw": [
		"{goal}……随便吧，{behaviour}都行。",
		"……我把{object}放回去了。",
		"{event}你们定就好。",
	],
	"check": [
		"{goal}，{object}的数目我得再看一遍。",
		"等一下，{behaviour}之前让我先核一遍。",
		"{other}签过字没有？",
	],
}

## 行为回应从排班动作推导：任务 + 手段（approach）
static func behaviour_of(task: String, approach: String) -> String:
	if task == "rest" or task == "":
		return "withdraw"
	match approach:
		"order", "force":
			return "comply"
		"negotiate":
			return "plead"
		"offer":
			return "comply"
		_:
			return "avoid" if task != "archive" else "check"


## 组装四源。event 为空时退化到"只有关注点"的最小上下文。
static func context(actor: Dictionary, others: Array = [], event: Dictionary = {},
		board_row: Dictionary = {}, conditions: Dictionary = {}) -> Dictionary:
	var who := str(event.get("other_name", ""))
	if who == "" and not others.is_empty():
		who = str((others[0] as Dictionary).get("name", ""))
	# 关注点：优先"本节目标"，其次张力——目标才是他此刻真的在意的事
	var concern := str(actor.get("goal_current", actor.get("tension", "")))
	var cond_id := str(actor.get("condition_id", ""))
	if conditions.has(cond_id):
		var c: Dictionary = conditions[cond_id]
		var needs: Array = c.get("needs", [])
		var stressors: Array = c.get("stressors", [])
		if not needs.is_empty():
			concern = str(needs[0])
		if not stressors.is_empty():
			concern = str(stressors[0]) if concern == "" else concern
	var task := str(board_row.get("task", ""))
	var approach := str(board_row.get("approach", ""))
	return {
		"event": str(event.get("label", "")),
		"event_text": str(event.get("text", "")),
		"other": who,
		"object": str(actor.get("object", "班表")),
		"need": concern,
		"stressor": str(actor.get("stressor", concern)),
		# 环境评价重写过的目标优先；没有才退回出生时的 goal
		"goal": str(actor.get("goal_current", actor.get("goal", ""))),
		# 槽位里要放中文，否则句子会读成"随便吧，withdraw 都行"
		"behaviour": str(BEHAVIOUR_CN.get(behaviour_of(task, approach), "算了")),
		"behaviour_id": behaviour_of(task, approach),
		"task": task,
		"approach": approach,
	}


## 由四源生成候选句。同一上下文不同骨架 → 不同句子。
static func compose(ctx: Dictionary, limit: int = 6, family: String = "") -> Array:
	# 骨架按英文 id 索引；ctx["behaviour"] 是给人看的中文
	var beh := str(ctx.get("behaviour_id", ctx.get("behaviour", "avoid")))
	var frames: Array = FRAMES.get(beh, FRAMES["avoid"]) as Array
	var full: Array = []
	var partial: Array = []
	for f in frames:
		var rendered: Dictionary = DT.render(str(f), ctx)
		var item := {
			"bbcode": str(rendered["bbcode"]),
			"plain": str(DT.plain(str(f), ctx)),
			"behaviour": beh,
			"used": rendered["used"],
			"missing": rendered["missing"],
		}
		# 骨架里填不满的槽会以 {xxx} 留在句子里，那就不是一句能说的话
		if (rendered["missing"] as Array).is_empty():
			full.append(item)
		else:
			partial.append(item)
	# 优先给完整可填的；一个都没有时才退到缺口最少的，避免 NPC 念出占位符
	var pool: Array = full if not full.is_empty() else partial
	pool.sort_custom(func(a, b):
		return ((a as Dictionary)["missing"] as Array).size() \
			< ((b as Dictionary)["missing"] as Array).size())
	# 手段族参与排序：不同应对方式先看到不同的骨架，
	# 否则选温和还是针对防御会读到同一句（真正的分族骨架是下一步）
	if family != "" and pool.size() > 1:
		var rot := absi(family.hash()) % pool.size()
		var rot_pool: Array = []
		for k in range(pool.size()):
			rot_pool.append(pool[(k + rot) % pool.size()])
		pool = rot_pool
	var out: Array = []
	for it in pool:
		out.append(it)
		if out.size() >= limit:
			break
	return out


## 组合空间上界：骨架 × 事件类型 × 相关人 × 行为 × 关注点。
## 用来回答"实际能产生的对话是否不止预设池"。
static func space_size(event_kinds: int, people: int, concerns: int,
		objects: int) -> Dictionary:
	var frames := 0
	for k in FRAMES:
		frames += (FRAMES[k] as Array).size()
	var bound := frames * maxi(1, event_kinds) * maxi(1, people) \
		* maxi(1, concerns) * maxi(1, objects)
	return {
		"frames": frames,
		"event_kinds": event_kinds,
		"people": people,
		"concerns": concerns,
		"objects": objects,
		"bound": bound,
	}


## 玩家意图掩码 → 实际说出的话。
## key = "family/verb"；每条都是管理者第一人称，可用 {other}{object}{goal} 槽。
const PLAYER_FRAMES := {
	"gentle/安抚": ["别急，先把{object}放一放。", "我不是来追责的，你说说看。"],
	"gentle/倾听": ["你讲，我听着。", "从头说，我不打断。"],
	"gentle/给台阶": ["这事换个说法也行，你自己怎么想。", "不用现在就答，你想清楚再说。"],
	"gentle/提供好处": ["{object}那边我给你留一份。", "这班我调轻一点，你先缓过来。"],
	"forceful/施压": ["{object}的事今天必须有说法。", "我不问第二遍。"],
	"forceful/命令": ["现在去，把{object}处理掉。", "照做，别问为什么。"],
	"forceful/威胁": ["再这样，下段你就不用排班了。", "记录里怎么写，你清楚。"],
	"forceful/限时": ["给你到这一段结束。", "下一段开始前我要结果。"],
	"deceive/隐瞒": ["{object}的事先不往外说。", "这件事就我们知道。"],
	"deceive/错误引导": ["{other}说你当时不在场，是这样吗。", "记录上写的和你说的不太一样。"],
	"deceive/假承诺": ["你把{object}交了，这事就算过去。", "我保证不写进你的档案。"],
	"deceive/假证据": ["这份记录上是你的字。", "有人看见你在{object}旁边。"],
	"defense/戳穿": ["别绕了。你刚才说的和{other}对不上。", "你不是记不清，你是不想说。"],
	"defense/给合理化借口": ["那种情况下谁都会这么做。", "换成我，大概也一样。"],
	"defense/顺着他": ["你说得通。那就按你的说法来。", "我信你这个解释。"],
	"probe/观察": ["……", "（不说话，看着他）"],
	"probe/试探": ["最近{object}那边不太对，你注意到了吗。", "这班里谁最累，你觉得。"],
	"probe/沉默": ["（等他自己开口）", "……"],
}


## 把 (family, verb) 渲染成玩家台词。没有对应骨架时给出中性问句，绝不返回空。
static func player_line(family: String, verb: String, ctx: Dictionary) -> String:
	var key := "%s/%s" % [family, verb]
	var rows: Array = PLAYER_FRAMES.get(key, []) as Array
	if rows.is_empty():
		for k in PLAYER_FRAMES.keys():
			if str(k).begins_with(family + "/"):
				rows = PLAYER_FRAMES[k] as Array
				break
	if rows.is_empty():
		# 兜底句也必须渲染：原来这里直接返回带 {object} 的模板串，
		# 于是笔录上真的印出"你把{object}的事说清楚。"
		var fb := "你把{object}的事说清楚。" if str(ctx.get("object", "")) != "" else "你说说看。"
		return str(DT.plain(fb, ctx))
	var pick := absi((verb + str(ctx.get("other", ""))).hash()) % rows.size()
	return str(DT.plain(str(rows[pick]), ctx))
