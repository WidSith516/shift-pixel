extends RefCounted
## 驱动链路：把玩法状态序列化成前文 → 取模型分 → 按分差决策 → 套语气层。
##
## 四项决定（用户确认）：
##   1. 前文用**结构化标签行**，不用自然语言段落（长度可控、稳定）
##   2. 特征＝六项 + 事件原文 + 行为回应 + 机构指标 + 记忆摘要
##      + **对玩家/对话人的信赖与沟通程度**（不是总体信任）
##   3. 选择＝**小分差去确定性**：前二名差距小于阈值时按种子挑一个，
##      保证"固定上下文可复现、换上下文会变"
##   4. 说法＝**三档语气层**，用前后缀修饰拼接，不重写句子（压缩内容）

const MARGIN := 0.35

## 语气档：prefix 加在句首，transform 决定断句方式
const VOICES := {
	"terse": {"label": "简", "prefix": "",
		"rule": "cut_first"},
	"roundabout": {"label": "绵", "prefix": "……",
		"rule": "keep"},
	"fragment": {"label": "碎", "prefix": "",
		"rule": "stutter"},
}


## ---------- 特征 ----------

## 结构化标签行。顺序固定，方便对比与调试。
static func serialize(ctx: Dictionary, ai: Dictionary, inst: Dictionary = {},
		metrics: Dictionary = {}) -> String:
	var lines: Array = []
	lines.append("name: %s" % str(ctx.get("name", "")))
	lines.append("goal: %s" % str(ctx.get("goal", "")))
	lines.append("tension: %s" % str(ctx.get("tension", "")))
	lines.append("diagnosis: %s %.2f" % [str(ctx.get("diagnosis", "")),
		float(ctx.get("severity", 0.0))])
	# 防御叠加，带权重
	var defs: Array = []
	for d in (ctx.get("defenses", []) as Array):
		var dd: Dictionary = d
		defs.append("%s:%.2f" % [str(dd.get("id", "")), float(dd.get("weight", 0.0))])
	lines.append("defence: %s" % (", ".join(defs) if not defs.is_empty() else "none"))
	# 对对话人的信赖与沟通程度（区别于总体信任）
	lines.append("trust_to_interlocutor: %.2f" % float(inst.get("trust", 0.0)))
	lines.append("openness: %.2f" % float(inst.get("openness", 0.0)))
	lines.append("self_state: fatigue=%d anger=%d sick=%s" % [
		int(ai.get("fatigue", 0)), int(ai.get("anger", 0)),
		"yes" if bool(ai.get("sick", false)) else "no"])
	# 机构指标：让他对处境有感知
	lines.append("institution: assessment=%d order=%d scrutiny=%d" % [
		int(metrics.get("assessment", 0)), int(metrics.get("order", 0)),
		int(metrics.get("scrutiny", 0))])
	# 事件原文 + 行为回应
	lines.append("event: %s" % str(ctx.get("event_text", ctx.get("event", ""))))
	lines.append("behaviour: %s" % str(ctx.get("behaviour", "")))
	# 记忆摘要，最多三条
	var mems: Array = (inst.get("memories", []) as Array)
	if not mems.is_empty():
		var take := mini(3, mems.size())
		var bits: Array = []
		for i in range(take):
			bits.append(str(mems[i]))
		lines.append("memory: %s" % " | ".join(bits))
	return "\n".join(lines)


## ---------- 选择 ----------

## logits → 选择。分差 >= margin 用 argmax；否则在近分候选里按种子挑。
## 返回 {index, mode, margin}
static func choose(logits: Array, seed_text: String, margin: float = MARGIN) -> Dictionary:
	if logits.is_empty():
		return {"index": -1, "mode": "empty", "margin": 0.0}
	var best := 0
	for i in range(1, logits.size()):
		if float(logits[i]) > float(logits[best]):
			best = i
	if logits.size() == 1:
		return {"index": best, "mode": "argmax", "margin": 0.0}
	var second := -1
	for i in range(logits.size()):
		if i == best:
			continue
		if second < 0 or float(logits[i]) > float(logits[second]):
			second = i
	var gap := absf(float(logits[best]) - float(logits[second]))
	if gap >= margin:
		return {"index": best, "mode": "argmax", "margin": gap}
	# 近分：把落在 margin 内的都算候选，按种子取一个
	var tied: Array = []
	for i in range(logits.size()):
		if absf(float(logits[best]) - float(logits[i])) < margin:
			tied.append(i)
	var pick := absi(seed_text.hash()) % tied.size()
	return {"index": int(tied[pick]), "mode": "tie", "margin": gap}


## ---------- 语气 ----------

## 角色 → 语气档。按 id 稳定分配，同一角色永远同一档。
static func voice_of(actor: Dictionary) -> String:
	var keys := ["terse", "roundabout", "fragment"]
	return str(keys[absi(str(actor.get("id", "")).hash()) % keys.size()])


## 套语气：只做前后缀与断句，不重写内容（这样内容量不必翻倍）
static func apply_voice(line: String, voice: String, stage: String = "steady") -> String:
	var v: Dictionary = VOICES.get(voice, VOICES["terse"])
	var rule := str(v["rule"])
	var text := line
	if rule == "cut_first":
		# 简：能砍就砍。第一处逗号太靠前时退到第二处，避免砍出"他说行。"这种没信息量的半句
		var cut := text.find("，")
		if cut > 2:
			text = text.substr(0, cut) + "。"
		else:
			var cut2 := text.find("，", maxi(0, cut + 1))
			if cut2 > 2:
				text = text.substr(0, cut2) + "。"
		if (stage == "collapse" or stage == "edge") and text.length() > 16:
			text = text.substr(0, 16) + "。"
	elif rule == "stutter":
		# 碎：把逗号变成停顿，结尾再补一次
		text = text.replace("，", "……")
		var tail := "……"
		if text.ends_with("。"):
			text = text.substr(0, text.length() - 1) + tail + "。"
		else:
			text = text + tail
	var prefix := str(v["prefix"])
	if prefix != "" and stage != "collapse":
		# 句首已经有"他说"，再加"他绕了一下才说："会读成两句
		for lead in ["他说了", "他说"]:
			if text.begins_with(lead):
				text = text.substr(lead.length())
				break
		text = prefix + text
	return text
