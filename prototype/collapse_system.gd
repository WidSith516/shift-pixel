extends RefCounted
## 防御失效状态机：前兆 → 临界 → 崩溃。
##
## 设计依据（用户确认）：
##  - 完整状态机，由强度与持续时长驱动
##  - 前兆可观察、临界可干预、崩溃不可逆
##  - 只能通过沟通、观察、精神分析绘制图谱了解，不给 UI 提示
##
## 状态：
##   stable    —— 防御在正常工作
##   warning   —— 前兆：可观察的行为变化出现，但还没到临界
##   critical  —— 临界：防御快撑不住了，干预窗口很小
##   collapsed —— 崩溃：防御失效，行为模式突变
##
## 驱动：
##   每个防御有 stress 累积（来自需求缺口、事件压力、被点破）
##   stress 过阈值 → warning
##   继续累积 → critical
##   再累积或遇到触发 → collapsed

const STATES := ["stable", "warning", "critical", "collapsed"]

## 每种防御的前兆与崩溃表现（只写可观察的）
const COLLAPSE_PATTERNS := {
	"intellectualizing": {
		"warning": ["分析越来越快", "句子越来越短", "开始用更多术语"],
		"critical": ["重复同一句话", "被问就绕回同一个解释"],
		"collapsed": ["突然沉默", "不再解释任何事"],
		"trigger": "被指出「你只是在分析」",
		"repair": "给一件具体可做的事",
	},
	"projection": {
		"warning": ["开始注意别人的小动作", "说话带刺"],
		"critical": ["直接说别人在针对自己", "拒绝解释"],
		"collapsed": ["把最亲近的人当成敌人", "彻底切断"],
		"trigger": "被反驳「你想多了」",
		"repair": "不争辩，用第三方事实",
	},
	"reaction_formation": {
		"warning": ["对某个人格外客气", "抢着干活"],
		"critical": ["过度照顾到让人不适", "不肯停下来"],
		"collapsed": ["突然爆发", "说出一直憋着的话"],
		"trigger": "被感谢或被夸",
		"repair": "给他拒绝的空间",
	},
	"denial": {
		"warning": ["更坚持说自己没事", "身体症状加重"],
		"critical": ["手抖到拿不住东西", "站起来会晃"],
		"collapsed": ["倒下", "或者终于承认"],
		"trigger": "被当面指出问题",
		"repair": "不点破，降低负荷",
	},
	"splitting": {
		"warning": ["对同一个人的评价开始摇摆", "说「他以前不是这样」"],
		"critical": ["开始把所有人都归为不可靠", "拒绝合作"],
		"collapsed": ["彻底切断所有关系", "只信任一个人"],
		"trigger": "被迫在两个人之间选边",
		"repair": "不站队，拆成具体行为",
	},
	"numbing": {
		"warning": ["讲述时越来越平", "对关心没有反应"],
		"critical": ["讲自己的事像讲别人", "被问感受时说「没有」"],
		"collapsed": ["某个触发点突然崩溃", "哭到停不下来"],
		"trigger": "遇到与过去相似的情境",
		"repair": "给具体问题，不要求情绪",
	},
	"avoidance": {
		"warning": ["绕的路线变长", "开始找借口不去"],
		"critical": ["连吃饭都不去", "在门口站很久不进去"],
		"collapsed": ["完全无法出门", "把自己关起来"],
		"trigger": "被强迫面对",
		"repair": "给替代路径，不强迫",
	},
	"omnipotence": {
		"warning": ["越来越累但不肯放手", "开始自己加班"],
		"critical": ["手抖但继续干", "拒绝所有人的帮助"],
		"collapsed": ["倒下", "或者活做不完"],
		"trigger": "被抢走活",
		"repair": "把活拆小，明确请他分一部分",
	},
	"passive_aggression": {
		"warning": ["拖延变久", "开始「忘记」"],
		"critical": ["公开抱怨", "用客气话刺人"],
		"collapsed": ["正面爆发", "把积压的事一次说出来"],
		"trigger": "被追责",
		"repair": "把任务写清楚，要他当场确认",
	},
	"projective_identification": {
		"warning": ["不断试探", "问「你是不是讨厌我」"],
		"critical": ["对方开始真的按他的预期反应", "他说「果然」"],
		"collapsed": ["关系彻底变成他最怕的样子", "把人推开后再也不接近"],
		"trigger": "对方也情绪化回应",
		"repair": "不按他的剧本走，离开现场",
	},
	"turning_against_self": {
		"warning": ["更多道歉", "说自己不好"],
		"critical": ["手上出现掐痕", "拒绝被关心"],
		"collapsed": ["自伤行为", "完全否定自己"],
		"trigger": "被批评或被拒绝",
		"repair": "把责任放回事情上",
	},
	"dissociative_denial": {
		"warning": ["问到某件事会停顿变长", "眼神开始空"],
		"critical": ["说不记得，但出汗", "语气像换了个人"],
		"collapsed": ["完全断片", "几个小时后才回来"],
		"trigger": "被追问细节",
		"repair": "不追问，换时间再说",
	},
	"primitive_idealization": {
		"warning": ["更频繁提到某个人", "替那个人解释一切"],
		"critical": ["只听那个人的话", "别人说什么都听不进"],
		"collapsed": ["那个人让他失望时彻底崩塌", "或者转向极端贬低"],
		"trigger": "理想化对象犯错",
		"repair": "让他看见局限，给别的支点",
	},
	"acting_out": {
		"warning": ["动作变大", "摔东西"],
		"critical": ["摔门", "突然离开"],
		"collapsed": ["冲突升级", "伤人或自伤"],
		"trigger": "被当场制止",
		"repair": "先接住行为，事后单独问",
	},
	"devaluation": {
		"warning": ["开始用轻蔑的称呼", "提起旧事"],
		"critical": ["公开贬低", "拒绝同处一室"],
		"collapsed": ["彻底断交", "或者转向攻击"],
		"trigger": "被要求和解",
		"repair": "不接他的贬低，只谈具体的事",
	},
	"idealization": {
		"warning": ["过度赞美", "替对方找理由"],
		"critical": ["听不得别人说对方不好", "开始疏远说坏话的人"],
		"collapsed": ["对方让他失望时彻底崩塌"],
		"trigger": "对方做出不符合形象的事",
		"repair": "让他看见具体局限",
	},
	"distancing": {
		"warning": ["更多用第三人称", "说话更抽象"],
		"critical": ["不再用「我」", "把自己当案例讲"],
		"collapsed": ["完全抽离", "像在讲别人的事"],
		"trigger": "被要求用第一人称",
		"repair": "不拆穿，用具体的事拉回来",
	},
	"checking": {
		"warning": ["检查次数变多", "重做变频繁"],
		"critical": ["检查到影响进度", "不敢交出去"],
		"collapsed": ["无法完成任何事", "或者彻底放弃检查"],
		"trigger": "被催促",
		"repair": "给一次明确的确认，给书面凭据",
	},
	"somatizing": {
		"warning": ["更多身体抱怨", "频繁揉一个位置"],
		"critical": ["疼到影响工作", "站不起来"],
		"collapsed": ["真的病倒", "或者不再提"],
		"trigger": "被质疑装病",
		"repair": "相信他的疼，给实际休息",
	},
	"scanning": {
		"warning": ["更多看出口", "坐得更靠墙"],
		"critical": ["无法坐下", "一直站着观察"],
		"collapsed": ["无法进入任何房间", "或者完全放弃警戒"],
		"trigger": "突然的声响",
		"repair": "给他靠墙的位置，提前告知变化",
	},
	"humor": {
		"warning": ["更多玩笑", "把更严重的事说成段子"],
		"critical": ["别人认真时也在开玩笑", "无法停止"],
		"collapsed": ["突然不说话了", "或者哭着说笑话"],
		"trigger": "被认真追问",
		"repair": "不跟着笑，单独问",
	},
	"sublimation": {
		"warning": ["工作更细", "花更多时间打磨"],
		"critical": ["无法交付", "反复重做"],
		"collapsed": ["彻底停下", "或者做出来的东西不能用"],
		"trigger": "被要求按时交",
		"repair": "给明确的交付物，肯定他的活",
	},
	"devaluation_of_self": {
		"warning": ["更多自贬", "提前道歉"],
		"critical": ["拒绝任何任务", "说自己做不了"],
		"collapsed": ["完全退出", "不再参与任何事"],
		"trigger": "被表扬或被托付",
		"repair": "给具体的活，不接他的自贬",
	},
	"projective_identification_weak": {
		"warning": ["更多假设对方不高兴", "反复安抚"],
		"critical": ["对方真的烦了", "他说「我就知道」"],
		"collapsed": ["关系变得紧张", "他更加确信自己的判断"],
		"trigger": "对方表现出不耐烦",
		"repair": "直接说没事，不反复确认",
	},
	"social_smiling": {
		"warning": ["笑得更频繁", "更少说话"],
		"critical": ["面部僵硬", "笑的时候眼睛不动"],
		"collapsed": ["突然不笑了", "或者哭出来"],
		"trigger": "被单独问真实状态",
		"repair": "单独问，给不用笑的空间",
	},
	"triangulation": {
		"warning": ["更多找第三方说", "开始传话"],
		"critical": ["两个人完全通过第三方沟通"],
		"collapsed": ["第三方被卷进来", "关系变成三角"],
		"trigger": "第三方拒绝传话",
		"repair": "要求直接对话",
	},
	"suppression": {
		"warning": ["更多说「现在不想」", "更少表达"],
		"critical": ["明显在压着", "手会握紧"],
		"collapsed": ["压不住，一次爆发", "或者彻底麻木"],
		"trigger": "被逼现在说",
		"repair": "记住这件事，过一段时间再问",
	},
	"identification_aggressor": {
		"warning": ["开始用规矩压人", "对新人更严"],
		"critical": ["重复自己受过的对待"],
		"collapsed": ["真的伤害更弱的人", "或者意识到并崩溃"],
		"trigger": "被指出「你跟他们一样」",
		"repair": "不给他对更弱者的权力",
	},
}

## 初始化一个防御的失效状态
static func init_collapse_state() -> Dictionary:
	return {
		"state": "stable",
		"stress": 0.0,
		"age_in_state": 0,
		"episodes": 0,
	}

## 每 tick 推进：累积 stress
## 返回状态变化
static func tick(state: Dictionary, intensity: float, external_pressure: float = 0.0) -> Dictionary:
	if not state.has("state"):
		state.merge(init_collapse_state(), true)
	var prev := str(state.state)
	# 强度越高，stress 涨得越快
	var gain := 0.06 * intensity + external_pressure * 0.15
	state["stress"] = snappedf(clampf(float(state.get("stress", 0.0)) + gain, 0.0, 1.5), 0.01)
	state["age_in_state"] = int(state.get("age_in_state", 0)) + 1

	var s := float(state.stress)
	var new_state := prev
	if prev == "collapsed":
		new_state = "collapsed"
	elif s >= 1.0:
		new_state = "collapsed"
	elif s >= 0.75:
		new_state = "critical"
	elif s >= 0.45:
		new_state = "warning"
	else:
		new_state = "stable"
	if new_state != prev:
		state["state"] = new_state
		state["age_in_state"] = 0
		if new_state == "collapsed":
			state["episodes"] = int(state.get("episodes", 0)) + 1
		return {"changed": true, "from": prev, "to": new_state, "stress": s}
	return {"changed": false, "from": prev, "to": new_state, "stress": s}

## 干预：降低 stress
static func intervene(state: Dictionary, amount: float) -> Dictionary:
	if str(state.get("state", "")) == "collapsed":
		return {"ok": false, "reason": "already_collapsed"}
	var prev := float(state.get("stress", 0.0))
	state["stress"] = snappedf(maxf(0.0, prev - amount), 0.01)
	# 降到阈值以下会回落状态
	var s := float(state.stress)
	var new_state := str(state.get("state", "stable"))
	if s < 0.45:
		new_state = "stable"
	elif s < 0.75:
		new_state = "warning"
	else:
		new_state = "critical"
	state["state"] = new_state
	state["age_in_state"] = 0
	return {"ok": true, "from": prev, "to": float(state.stress), "state": new_state}

## 触发：被点破时可能直接跳到临界
static func trigger(state: Dictionary, severity: float = 0.5) -> Dictionary:
	if str(state.get("state", "")) == "collapsed":
		return {"ok": false, "reason": "already_collapsed"}
	var prev := float(state.get("stress", 0.0))
	state["stress"] = snappedf(clampf(prev + severity, 0.0, 1.5), 0.01)
	var s := float(state.stress)
	if s >= 1.0:
		state["state"] = "collapsed"
		state["episodes"] = int(state.get("episodes", 0)) + 1
	elif s >= 0.75:
		state["state"] = "critical"
	elif s >= 0.45:
		state["state"] = "warning"
	return {"ok": true, "from": prev, "to": s, "state": str(state.state)}

## 恢复：崩溃后慢慢恢复（不可逆，但可以部分恢复）
static func recover(state: Dictionary, amount: float = 0.3) -> Dictionary:
	if str(state.get("state", "")) != "collapsed":
		return {"ok": false, "reason": "not_collapsed"}
	state["stress"] = snappedf(maxf(0.0, float(state.get("stress", 1.0)) - amount), 0.01)
	if float(state.stress) < 0.75:
		state["state"] = "critical"
	return {"ok": true, "stress": float(state.stress), "state": str(state.state)}

## 读取可观察的前兆
static func observable(state: Dictionary, defense_id: String) -> Array:
	var s := str(state.get("state", "stable"))
	if s == "stable":
		return []
	var pattern: Dictionary = COLLAPSE_PATTERNS.get(defense_id, {})
	if pattern.is_empty():
		return []
	return (pattern.get(s, []) as Array).duplicate()

## 读取触发与修复方式
static func guidance(defense_id: String) -> Dictionary:
	var p: Dictionary = COLLAPSE_PATTERNS.get(defense_id, {})
	if p.is_empty():
		return {}
	return {"trigger": str(p.get("trigger", "")), "repair": str(p.get("repair", ""))}

## 玩家能看到的全部（不含数值）
static func observe(person: Dictionary) -> Dictionary:
	var st: Dictionary = person.get("defense_state", {})
	var active: Dictionary = st.get("active", {})
	var out: Array = []
	for did in active:
		var a: Dictionary = active[did]
		var cs: Dictionary = a.get("collapse", {})
		if cs.is_empty():
			continue
		var obs := observable(cs, str(did))
		if obs.is_empty():
			continue
		out.append({
			"defense": str(did),
			"state_hint": _state_hint(str(cs.get("state", "stable"))),
			"observable": obs,
		})
	return {"signals": out, "note": "只有异常被看到。正常的时候什么也看不到。"}

static func _state_hint(s: String) -> String:
	match s:
		"warning": return "有点不对"
		"critical": return "快撑不住了"
		"collapsed": return "已经变了"
	return ""

## 给一个人初始化所有活跃防御的 collapse 状态
static func init_person(person: Dictionary) -> void:
	var st: Dictionary = person.get("defense_state", {})
	var active: Dictionary = st.get("active", {})
	for did in active:
		var a: Dictionary = active[did]
		if not a.has("collapse"):
			a["collapse"] = init_collapse_state()
	person["defense_state"] = st

## 每 tick 推进一个人的所有活跃防御
static func tick_person(person: Dictionary, external_pressure: float = 0.0) -> Array:
	var out: Array = []
	var st: Dictionary = person.get("defense_state", {})
	var active: Dictionary = st.get("active", {})
	for did in active:
		var a: Dictionary = active[did]
		if not a.has("collapse"):
			a["collapse"] = init_collapse_state()
		var r := tick(a.collapse, float(a.get("intensity", 0.5)), external_pressure)
		if bool(r.get("changed", false)):
			out.append({"defense": str(did), "from": str(r.from), "to": str(r.to)})
	return out