extends RefCounted
## 协作协议层：两个人的防御状态如何实际阻碍信息传递与任务完成。
##
## 这是本项目此前最大的缺口：防御机制此前只存在于数据与展示层，
## 从未真正阻碍协作。这里把它做成可计算的协作障碍。
##
## 核心机制：
##   协作 = 信息传递 + 共同执行
##   每个人的防御会：
##     1. 损失信息（他说出来的不是他想的）
##     2. 误读对方（他听到的不是对方说的）
##     3. 增加确认轮次（要反复问才敢动）
##     4. 可能触发冲突（说不到一块去）
##   防御越强（intensity 越高），以上四项越重。
##
## 不同防御有不同的阻碍方式与对应的有效应对。

const DEF = preload("res://defense_engine.gd")

## 每种防御的协作阻碍方式
## 字段：
##   info_loss      信息损失（0-1，乘 intensity）
##   misread        误读对方的概率
##   extra_rounds   额外确认轮次
##   conflict       冲突概率增量
##   block_kind     阻碍的具体表现
const COOP_IMPACT := {
	"intellectualizing": {
		"info_loss": 0.35, "misread": 0.10, "extra_rounds": 1, "conflict": 0.05,
		"block_kind": "只给分析，不给实情",
		"detail": "他把「我很难受」说成「这个流程有问题」。对方拿到的是分析，不是他真正需要什么。",
	},
	"projection": {
		"info_loss": 0.20, "misread": 0.45, "extra_rounds": 1, "conflict": 0.25,
		"block_kind": "把队友的沉默读成敌意",
		"detail": "队友只是没说话，他已经认定对方在针对自己，于是先发制人。",
	},
	"reaction_formation": {
		"info_loss": 0.40, "misread": 0.15, "extra_rounds": 1, "conflict": 0.10,
		"block_kind": "过度客气，真话不说",
		"detail": "他抢着替对方干活，但不说自己其实不愿意。对方以为他乐意。",
	},
	"humor": {
		"info_loss": 0.30, "misread": 0.20, "extra_rounds": 0, "conflict": 0.05,
		"block_kind": "把严重的事说成段子",
		"detail": "队友分不清他是在开玩笑还是真的撑不住，于是按玩笑处理。",
	},
	"sublimation": {
		"info_loss": 0.15, "misread": 0.05, "extra_rounds": 1, "conflict": 0.02,
		"block_kind": "埋头做，不沟通",
		"detail": "他把所有力气放在活上，队友不知道进度，也不敢打断。",
	},
	"denial": {
		"info_loss": 0.45, "misread": 0.10, "extra_rounds": 1, "conflict": 0.10,
		"block_kind": "说没事，实际撑不住",
		"detail": "队友按「没事」安排后续，直到他倒下才发现判断错了。",
	},
	"splitting": {
		"info_loss": 0.25, "misread": 0.50, "extra_rounds": 2, "conflict": 0.35,
		"block_kind": "把队友归为不可靠",
		"detail": "昨天还夸的人，今天因为一件小事被归到「没救的那类」，拒绝再合作。",
	},
	"numbing": {
		"info_loss": 0.50, "misread": 0.10, "extra_rounds": 1, "conflict": 0.02,
		"block_kind": "语气平得像念清单",
		"detail": "他讲重要的事时没有起伏，队友以为不重要，漏掉了关键信息。",
	},
	"avoidance": {
		"info_loss": 0.40, "misread": 0.15, "extra_rounds": 2, "conflict": 0.05,
		"block_kind": "绕着走，拒绝接触",
		"detail": "他避开那个房间，也避开那个人。协作没法开始。",
	},
	"distancing": {
		"info_loss": 0.35, "misread": 0.20, "extra_rounds": 1, "conflict": 0.05,
		"block_kind": "用第三人称说自己的事",
		"detail": "他说「这个人觉得累」，队友不知道该对谁说话。",
	},
	"checking": {
		"info_loss": 0.05, "misread": 0.05, "extra_rounds": 2, "conflict": 0.02,
		"block_kind": "反复确认，拖慢进度",
		"detail": "同一件事要问三遍，队友烦了，但他是真的不敢信自己。",
	},
	"somatizing": {
		"info_loss": 0.30, "misread": 0.10, "extra_rounds": 1, "conflict": 0.03,
		"block_kind": "说身体难受，不说心里的事",
		"detail": "队友以为他需要休息，其实他需要的是有人接住他的情绪。",
	},
	"scanning": {
		"info_loss": 0.15, "misread": 0.25, "extra_rounds": 1, "conflict": 0.08,
		"block_kind": "不停看出口，听不进话",
		"detail": "他在确认环境安全，队友说的话只听到一半。",
	},
	"idealization": {
		"info_loss": 0.30, "misread": 0.35, "extra_rounds": 0, "conflict": 0.10,
		"block_kind": "把队友想得太好，不敢说不",
		"detail": "他不敢指出队友的错误，问题被放过。",
	},
	"devaluation": {
		"info_loss": 0.20, "misread": 0.40, "extra_rounds": 1, "conflict": 0.30,
		"block_kind": "拒绝接受帮助",
		"detail": "队友递过来的东西他不接，因为「那人不可靠」。",
	},
	"omnipotence": {
		"info_loss": 0.25, "misread": 0.10, "extra_rounds": 1, "conflict": 0.15,
		"block_kind": "什么都自己扛，不让插手",
		"detail": "队友想帮忙被挡回去，活堆在他一个人身上。",
	},
	"passive_aggression": {
		"info_loss": 0.35, "misread": 0.30, "extra_rounds": 2, "conflict": 0.20,
		"block_kind": "答应但拖着",
		"detail": "他说「好」，然后忘了关键步骤。队友以为已经完成。",
	},
	"identification_aggressor": {
		"info_loss": 0.20, "misread": 0.25, "extra_rounds": 1, "conflict": 0.28,
		"block_kind": "用自己被对待的方式对待队友",
		"detail": "他把受过的规矩用在更弱的人身上，队友感到被压。",
	},
	"acting_out": {
		"info_loss": 0.45, "misread": 0.35, "extra_rounds": 0, "conflict": 0.45,
		"block_kind": "不说直接做",
		"detail": "他用行动代替语言，队友只能看到结果，不知道发生了什么。",
	},
	"turning_against_self": {
		"info_loss": 0.35, "misread": 0.20, "extra_rounds": 1, "conflict": 0.10,
		"block_kind": "把错都揽到自己身上",
		"detail": "队友想追责时他已经先自责，问题被情绪盖住。",
	},
	"dissociative_denial": {
		"info_loss": 0.60, "misread": 0.15, "extra_rounds": 2, "conflict": 0.05,
		"block_kind": "问到就空了",
		"detail": "刚才还在讨论的事，一问就说不记得。队友不知道能信哪一句。",
	},
	"primitive_idealization": {
		"info_loss": 0.30, "misread": 0.40, "extra_rounds": 1, "conflict": 0.20,
		"block_kind": "只听某一个人的",
		"detail": "他只信某个人说的，其他队友的话进不去。",
	},
	"devaluation_of_self": {
		"info_loss": 0.25, "misread": 0.20, "extra_rounds": 1, "conflict": 0.08,
		"block_kind": "还没做就说不行",
		"detail": "队友还没安排他就先道歉，安排不下去。",
	},
	"projective_identification": {
		"info_loss": 0.50, "misread": 0.55, "extra_rounds": 2, "conflict": 0.55,
		"block_kind": "把人逼成他怕的样子",
		"detail": "他不断试探，直到队友真的发火，然后说「果然如此」。",
	},
	"projective_identification_weak": {
		"info_loss": 0.35, "misread": 0.35, "extra_rounds": 1, "conflict": 0.25,
		"block_kind": "把没事问成有事",
		"detail": "他假设对方不高兴，反复安抚，对方本来没事被问烦了。",
	},
	"social_smiling": {
		"info_loss": 0.40, "misread": 0.25, "extra_rounds": 0, "conflict": 0.02,
		"block_kind": "一直笑，看不出状态",
		"detail": "他永远点头微笑，队友不知道他真实的想法。",
	},
	"triangulation": {
		"info_loss": 0.35, "misread": 0.40, "extra_rounds": 2, "conflict": 0.30,
		"block_kind": "拉第三个人进来",
		"detail": "两个人有话不直说，都去找第三个人传。",
	},
	"suppression": {
		"info_loss": 0.30, "misread": 0.08, "extra_rounds": 0, "conflict": 0.02,
		"block_kind": "先压着，以后再说",
		"detail": "他说「现在不想这个」，事情被搁置，队友以为过去了。",
	},
}

## 应对方式：每种防御有有效与无效的应对
## effective: 有效的应对（降低阻碍）
## ineffective: 无效甚至加重的应对
const COUNTER_STRATEGIES := {
	"intellectualizing": {
		"effective": ["给具体任务", "不问感受", "给可核对的事实"],
		"ineffective": ["追问你现在感觉怎样", "要求他敞开心扉"],
		"why": "他需要先有事可做，感受才会松动。直接问感受会让他更用力地分析。",
	},
	"projection": {
		"effective": ["不争辩", "引用第三方事实", "把话说成「我看到的」"],
		"ineffective": ["反驳他想多了", "说他敏感"],
		"why": "争辩会坐实他的敌意预期。用可核对的事实，他才可能自己松口。",
	},
	"reaction_formation": {
		"effective": ["直接问他愿不愿意", "给他拒绝的空间", "不接他的过度照顾"],
		"ineffective": ["夸他热心", "继续让他帮忙"],
		"why": "夸他热心会让他更不敢说不。给他拒绝的台阶，他才能说实话。",
	},
	"humor": {
		"effective": ["认真回应他的玩笑", "单独问他", "不跟着笑"],
		"ineffective": ["跟着开玩笑", "当众追问"],
		"why": "跟着笑会把话题带走。不笑、单独问，他才可能说真的。",
	},
	"sublimation": {
		"effective": ["给他明确的交付物", "肯定他的活", "不打断"],
		"ineffective": ["让他别做了", "说他太拼"],
		"why": "活是他的支撑。抽走活等于抽走支撑。",
	},
	"denial": {
		"effective": ["不点破", "降低负荷", "安排人陪着"],
		"ineffective": ["当面说他有问题", "强制休息"],
		"why": "点破会让他更用力地否认。降低负荷比说服有效。",
	},
	"splitting": {
		"effective": ["不站队", "拆成具体行为", "不评价人"],
		"ineffective": ["同意他说的", "跟着贬低那个人"],
		"why": "站队会强化分裂。只谈具体行为，他才可能重新看见那个人。",
	},
	"numbing": {
		"effective": ["给具体问题", "不要求情绪", "用文字"],
		"ineffective": ["要求他表达感受", "说他冷漠"],
		"why": "情绪通道是关的，具体问题还能走。",
	},
	"avoidance": {
		"effective": ["不强迫面对", "给替代路径", "让他自己选时机"],
		"ineffective": ["逼他去那个地方", "说他逃避"],
		"why": "强迫会让他躲得更远。给替代路径，他才可能绕回来。",
	},
	"distancing": {
		"effective": ["不拆穿他的说法", "用具体的事把他拉回来", "问他手上的活"],
		"ineffective": ["要求他用第一人称", "说他不在场"],
		"why": "拆穿会让他退得更远。用活把他拉回现场。",
	},
	"checking": {
		"effective": ["给一次明确的确认", "给书面凭据", "不催"],
		"ineffective": ["催他快点", "说他多疑"],
		"why": "凭据能替代反复确认。催会让他更不敢信自己。",
	},
	"somatizing": {
		"effective": ["相信他的疼", "给实际的休息", "不质疑"],
		"ineffective": ["说查不出问题", "说他装"],
		"why": "质疑会让疼更真。相信与实际休息才有效。",
	},
	"scanning": {
		"effective": ["给他靠墙的位置", "提前告知变化", "不站在他背后"],
		"ineffective": ["突然靠近", "说他神经质"],
		"why": "可预期能降低扫描。突然的动作会加剧。",
	},
	"idealization": {
		"effective": ["让他看见对方的具体局限", "不强化完美形象"],
		"ineffective": ["跟着夸那个人", "让他继续维护"],
		"why": "强化理想化会让失望来得更猛。",
	},
	"devaluation": {
		"effective": ["不接他的贬低", "只谈具体的事", "给那个人单独的机会"],
		"ineffective": ["跟着贬低", "强行让他们合作"],
		"why": "强行合作会坐实「不可靠」。单独给机会才可能翻案。",
	},
	"omnipotence": {
		"effective": ["把活拆小", "明确请他分一部分", "肯定他扛不住也正常"],
		"ineffective": ["夸他能干", "把更多活给他"],
		"why": "夸他能干会让他扛更多。明确请他分出来才有效。",
	},
	"passive_aggression": {
		"effective": ["把任务写清楚", "要他当场确认", "给他说不的机会"],
		"ineffective": ["相信他的「好」", "事后追责"],
		"why": "口头答应不算数。当场确认与书面任务才有效。",
	},
	"identification_aggressor": {
		"effective": ["不给他对更弱者的权力", "指出具体行为", "不强化规矩"],
		"ineffective": ["夸他守规矩", "让他带新人"],
		"why": "给权力会让他重复伤害。指出具体行为才可能打断。",
	},
	"acting_out": {
		"effective": ["先接住行为", "事后单独问", "给出口"],
		"ineffective": ["当场追责", "要求他解释"],
		"why": "行动化的人说不出原因。先接住，事后他才可能讲。",
	},
	"turning_against_self": {
		"effective": ["把责任放回事情上", "不让他独自承担", "明确说不是他的错"],
		"ineffective": ["跟着说他不好", "让他反省"],
		"why": "他已经把自己当靶子。再推一把会更深。",
	},
	"dissociative_denial": {
		"effective": ["不追问", "换时间再说", "用具体的事把人拉回来"],
		"ineffective": ["要求他回忆", "指出他前后不一"],
		"why": "追问会让他退得更深。用具体的事把他拉回现场。",
	},
	"primitive_idealization": {
		"effective": ["让他看见那个人的局限", "不强化完美形象", "给他别的支点"],
		"ineffective": ["跟着夸那个人", "让他更依赖"],
		"why": "理想化越强，崩塌时越狠。提前给别的支点。",
	},
	"devaluation_of_self": {
		"effective": ["给具体的活", "不接他的自贬", "做完再评价"],
		"ineffective": ["安慰他你很好", "让他先休息"],
		"why": "安慰没用。让他做成一件事，比说一百句有用。",
	},
	"projective_identification": {
		"effective": ["不按他的剧本走", "指出正在发生什么", "离开现场"],
		"ineffective": ["跟他争", "证明自己不是那种人"],
		"why": "争辩会坐实他的预期。不接招才可能断。",
	},
	"projective_identification_weak": {
		"effective": ["直接说没事", "不反复安抚", "给具体的事"],
		"ineffective": ["继续问你怎么了", "反复确认"],
		"why": "反复确认会把没事变成有事。",
	},
	"social_smiling": {
		"effective": ["单独问", "给不用笑的空间", "用书面"],
		"ineffective": ["当众问", "逼他表态"],
		"why": "他的笑是盔甲。没人看的时候才可能放下。",
	},
	"triangulation": {
		"effective": ["要求直接对话", "不当传话人", "把两个人放到一起"],
		"ineffective": ["替他传话", "分别听两边"],
		"why": "传话会让三角更牢。让他们直接说。",
	},
	"suppression": {
		"effective": ["记住这件事", "过一段时间再问", "给他准备好再说"],
		"ineffective": ["逼他现在说", "当没发生"],
		"why": "压抑的人会记账。给时间，但别忘。",
	},
}

## ─────────── 协作计算 ───────────

## 两个人协作：返回协作结果与阻碍明细
## a, b: 角色字典（需含 defense_state）
## task_id: 协作任务
## player_approach: 玩家采取的应对（对应 COUNTER_STRATEGIES 的 effective/ineffective）
static func collaborate(a: Dictionary, b: Dictionary, task_id: String, player_approach: String = "") -> Dictionary:
	var a_state: Dictionary = a.get("defense_state", {})
	var b_state: Dictionary = b.get("defense_state", {})
	var a_active: Dictionary = a_state.get("active", {})
	var b_active: Dictionary = b_state.get("active", {})

	var blockers: Array = []
	var total_info_loss := 0.0
	var total_misread := 0.0
	var total_rounds := 0
	var total_conflict := 0.0

	for entry in [["a", a_active], ["b", b_active]]:
		var who := str(entry[0])
		var active: Dictionary = entry[1]
		for did in active:
			var impact: Dictionary = COOP_IMPACT.get(str(did), {})
			if impact.is_empty():
				continue
			var intensity := float((active[did] as Dictionary).get("intensity", 0.5))
			var loss := float(impact.info_loss) * intensity
			var mis := float(impact.misread) * intensity
			var rounds := int(ceil(float(impact.extra_rounds) * intensity))
			var conf := float(impact.conflict) * intensity
			total_info_loss += loss
			total_misread += mis
			total_rounds += rounds
			total_conflict += conf
			var def := DEF.new()
			def.setup()
			var label := str((def.get_defense(str(did)) as Dictionary).get("label", str(did)))
			blockers.append({
				"who": who,
				"person_id": str(a.id if who == "a" else b.id),
				"defense_id": str(did),
				"label": label,
				"block_kind": str(impact.block_kind),
				"detail": str(impact.detail),
				"intensity": snappedf(intensity, 0.01),
				"info_loss": snappedf(loss, 0.01),
				"extra_rounds": rounds,
			})

	# 玩家的应对是否命中
	var counter_hit := false
	var counter_note := ""
	if player_approach != "":
		for did in COOP_IMPACT:
			var strat: Dictionary = COUNTER_STRATEGIES.get(str(did), {})
			if strat.is_empty():
				continue
			var eff: Array = strat.get("effective", [])
			var ineff: Array = strat.get("ineffective", [])
			if eff.has(player_approach):
				counter_hit = true
				counter_note = str(strat.get("why", ""))
				# 有效应对：降低阻碍
				total_info_loss *= 0.45
				total_misread *= 0.40
				total_rounds = maxi(0, total_rounds - 1)
				total_conflict *= 0.35
				break
			elif ineff.has(player_approach):
				counter_note = "这个应对会加重：" + str(strat.get("why", ""))
				total_info_loss *= 1.35
				total_misread *= 1.30
				total_rounds += 1
				total_conflict *= 1.5
				break

	# 结果
	var info_accuracy := clampf(1.0 - total_info_loss, 0.05, 1.0)
	var success := info_accuracy > 0.55 and total_conflict < 0.6
	var quality := snappedf(clampf(info_accuracy * (1.0 - total_conflict * 0.5), 0.0, 1.0), 0.01)
	return {
		"ok": true,
		"task": task_id,
		"info_accuracy": snappedf(info_accuracy, 0.01),
		"misread_chance": snappedf(clampf(total_misread, 0.0, 1.0), 0.01),
		"extra_rounds": total_rounds,
		"conflict_chance": snappedf(clampf(total_conflict, 0.0, 1.0), 0.01),
		"success": success,
		"quality": quality,
		"blockers": blockers,
		"counter_hit": counter_hit,
		"counter_note": counter_note,
		"needs_second_talk": total_rounds > 0 or not success,
	}

## 单人表达：他想说什么 vs 对方听到什么
static func message_distortion(person: Dictionary, intended: String) -> Dictionary:
	var state: Dictionary = person.get("defense_state", {})
	var active: Dictionary = state.get("active", {})
	var loss := 0.0
	var notes: Array = []
	var def := DEF.new()
	def.setup()
	for did in active:
		var impact: Dictionary = COOP_IMPACT.get(str(did), {})
		if impact.is_empty():
			continue
		var intensity := float((active[did] as Dictionary).get("intensity", 0.5))
		loss += float(impact.info_loss) * intensity
		var label := str((def.get_defense(str(did)) as Dictionary).get("label", str(did)))
		notes.append("%s：%s" % [label, str(impact.block_kind)])
	var heard := intended
	if loss > 0.6:
		heard = "（对方只听到了一部分，且可能理解反了）"
	elif loss > 0.35:
		heard = "（对方听到的是删减版）"
	elif loss > 0.15:
		heard = "（对方听到的略有出入）"
	return {
		"intended": intended,
		"heard": heard,
		"loss": snappedf(clampf(loss, 0.0, 1.0), 0.01),
		"notes": notes,
	}

## 给某个防御推荐应对
static func recommend_counter(defense_id: String) -> Dictionary:
	var strat: Dictionary = COUNTER_STRATEGIES.get(defense_id, {})
	if strat.is_empty():
		return {}
	return {
		"defense": defense_id,
		"effective": strat.get("effective", []),
		"ineffective": strat.get("ineffective", []),
		"why": str(strat.get("why", "")),
	}

## 所有防御的协作阻碍总览（给 UI 用）
static func overview() -> Array:
	var out: Array = []
	var def := DEF.new()
	def.setup()
	for did in COOP_IMPACT:
		var impact: Dictionary = COOP_IMPACT[did]
		var label := str((def.get_defense(str(did)) as Dictionary).get("label", str(did)))
		var strat: Dictionary = COUNTER_STRATEGIES.get(str(did), {})
		out.append({
			"id": str(did),
			"label": label,
			"block_kind": str(impact.get("block_kind", "")),
			"detail": str(impact.get("detail", "")),
			"info_loss": float(impact.get("info_loss", 0)),
			"misread": float(impact.get("misread", 0)),
			"extra_rounds": int(impact.get("extra_rounds", 0)),
			"conflict": float(impact.get("conflict", 0)),
			"effective": strat.get("effective", []),
			"ineffective": strat.get("ineffective", []),
		})
	out.sort_custom(func(x, y): return float(x.info_loss) > float(y.info_loss))
	return out