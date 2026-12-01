extends RefCounted
## 完整前文组装：把"人 / 说话方式 / 处境 / 身边人 / 最近 / 这一轮"拼成一张给模型看的卡。
##
## 用户要求：链路与环境社交因素要完整，口语化与口癖要因人而异。
## 所以这张卡不只是人物小传，它带三样以前没有的东西：
##   ① 处境：饮水/配给/设备/污染/秩序/监察 里**越线的那几条**，写成被感知到的样子
##   ② 身边：此刻同一分区的人、他与那人的关系、那人此刻的状态
##   ③ 说话：口语化程度 + 句长上限 + 口癖（来自 speech_style）
##
## 反过来的经验（实测）：写得越长越"管得死"，可用率越低。
## 所以每一节都设上限，整卡控制在 700 字内，超了就丢最不重要的那节。

const SS = preload("res://speech_style.gd")

const MAX_PRESENT := 2
const MAX_ENV := 3
const MAX_MEMORY := 2


## world: {stock{pollution...}, pollution, reliability, order, scrutiny,
##         present:[{name,state}], recent:[str]}
static func build(actor: Dictionary, ai: Dictionary, memories: Array,
		relation: float, world: Dictionary) -> String:
	var style := SS.resolve(actor)
	var name := str(actor.get("name", "某个人"))
	var lines: Array = ["【人物】%s，这栋封闭设施里的居民。" % name]
	lines.append("【说话】%s" % SS.describe(style))

	var long_goal := str(actor.get("goal", ""))
	var goal := str(actor.get("goal_current", ""))
	if goal == "":
		goal = long_goal
	if goal != "":
		lines.append("【最在意】%s" % goal)
	if long_goal != "" and goal != "" and goal != long_goal:
		lines.append("【他刚改了主意】以前想的是「%s」，现在先想「%s」" % [long_goal, goal])
	var tension := str(actor.get("tension", ""))
	if tension != "":
		lines.append("【说不出的话】%s" % tension)

	lines.append("【此刻】%s" % _state_text(ai))

	var env: Array = _env_lines(world)
	if not env.is_empty():
		lines.append("【处境】%s" % "；".join(env))

	var near: Array = _present_lines(world, name)
	if not near.is_empty():
		lines.append("【身边】%s" % "；".join(near))

	var mem: Array = _memory_lines(memories)
	if not mem.is_empty():
		lines.append("【最近】%s" % "；".join(mem))

	lines.append("【对管理者】%s" % _trust_text(relation))
	var tics: Array = style.get("tics", [])
	if not tics.is_empty():
		lines.append("【不许】旁白、解释、道歉、数字、引号；不要每句都用口癖")
	else:
		lines.append("【不许】旁白、解释、道歉、数字、引号")
	var samples: Array = style.get("samples", [])
	if not samples.is_empty():
		var q: Array = []
		for i in range(mini(3, samples.size())):
			q.append("「%s」" % str(samples[i]))
		lines.append("【他的语域，例】%s" % " / ".join(q))
	lines.append("只写他会说出口的那一句，%d 字以内。" % int(style.get("max_len", 12)))
	return "\n".join(lines)


static func _state_text(ai: Dictionary) -> String:
	var bits: Array = []
	if int(ai.get("fatigue", 0)) >= 60:
		bits.append("很累")
	if int(ai.get("anger", 0)) >= 50:
		bits.append("火气压不住")
	if bool(ai.get("sick", false)):
		bits.append("身上不舒服")
	if bits.is_empty():
		bits.append("还撑得住")
	return " · ".join(bits)


## 越线的处境事实，写成他感觉得到的样子。没越线的都不写——写全等于没写。
static func _env_lines(world: Dictionary) -> Array:
	var out: Array = []
	var stock: Dictionary = world.get("stock", {})
	if int(stock.get("water", 99)) <= 2:
		out.append("水快没了，桶底只剩一层泥")
	if int(stock.get("food", 99)) <= 2:
		out.append("配给箱空了")
	if int(world.get("reliability", 100)) <= 30:
		out.append("水泵时好时坏")
	if int(world.get("pollution", 0)) >= 55:
		out.append("屋里的味道压不住")
	if int(world.get("order", 100)) <= 30:
		out.append("这两天没人听安排")
	if int(world.get("scrutiny", 0)) >= 60:
		out.append("上面在查记录")
	return out.slice(0, MAX_ENV)


## 身边人：只写此刻同区的，带关系词和他自己的状态。
static func _present_lines(world: Dictionary, self_name: String) -> Array:
	var out: Array = []
	var present: Array = world.get("present", [])
	for i in range(mini(MAX_PRESENT, present.size())):
		var p: Dictionary = present[i]
		var nm := str(p.get("name", ""))
		if nm == "" or nm == self_name:
			continue
		var rel := str(p.get("relation", ""))
		var st := str(p.get("state", ""))
		var bit := nm
		if rel != "":
			bit += "（%s）" % rel
		if st != "":
			bit += "，%s" % st
		out.append(bit)
	return out


static func _memory_lines(memories: Array) -> Array:
	var out: Array = []
	for i in range(mini(MAX_MEMORY, memories.size())):
		var t := str(memories[i])
		if t != "":
			out.append(t)
	return out


static func _trust_text(relation: float) -> String:
	if relation >= 0.6:
		return "还算信得过他"
	if relation >= 0.3:
		return "不太确定他要什么"
	if relation >= 0.0:
		return "防着他"
	return "很怕他"
