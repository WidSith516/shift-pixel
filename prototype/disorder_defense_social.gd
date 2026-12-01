extends RefCounted
## 精神障碍 × 防御机制 × 社交 的深层联系。
##
## 设计依据（用户确认）：
##  - 障碍与防御是「平行两层」，不互为因果
##  - 障碍决定防御的默认强度（不是决定有哪些防御）
##  - 防御决定具体行为
##  - 关注 NPC 间社交与行为变化
##  - 应对措施要拓展到障碍层面
##
## 平行两层的意思：
##   障碍层：他怎么了（持续的状态）
##   防御层：他此刻在做什么来保护自己（可变的应对）
##   两层独立评分，但互相影响强度

const DEF = preload("res://defense_engine.gd")

## ─────────── 障碍层 ───────────

## 每种障碍的特征参数
## baseline_defense_boost: 对防御强度的基础加成（平行影响）
## social_pull: 社交倾向（正 = 靠近人，负 = 远离人）
## social_effect: 和别人相处时对关系的影响
const DISORDER_PROFILES := {
	"hypervigilance": {
		"label": "过度警觉",
		"baseline_defense_boost": 0.35,
		"social_pull": -0.5,
		"social_effect": -2.0,
		"trigger_topics": ["突然的声音", "背后有人", "计划变更"],
		"soothing": ["可预期的作息", "提前告知", "靠墙的位置"],
		"note": "他不是不想靠近人，是靠近让他更累。",
	},
	"dissociation": {
		"label": "解离",
		"baseline_defense_boost": 0.30,
		"social_pull": -0.3,
		"social_effect": -1.5,
		"trigger_topics": ["连续打断", "要求回忆细节", "多任务"],
		"soothing": ["不被打断的过渡时间", "具体的当下任务"],
		"note": "他会突然不在了，人还在，但不在了。",
	},
	"affective_numbing": {
		"label": "情感麻木",
		"baseline_defense_boost": 0.40,
		"social_pull": -0.2,
		"social_effect": -1.0,
		"trigger_topics": ["要求表态", "集体情绪场合", "被比较"],
		"soothing": ["低强度的陪伴", "不需要表现的场合"],
		"note": "他不是冷漠，是够不着自己的情绪。",
	},
	"intrusive_memory": {
		"label": "侵入性回忆",
		"baseline_defense_boost": 0.35,
		"social_pull": -0.4,
		"social_effect": -2.0,
		"trigger_topics": ["特定气味", "要求复述", "相似空间"],
		"soothing": ["可回避的路线", "不被追问"],
		"note": "有些东西会自己回来，他挡不住。",
	},
	"compulsive_checking": {
		"label": "强迫性检查",
		"baseline_defense_boost": 0.25,
		"social_pull": -0.1,
		"social_effect": -1.0,
		"trigger_topics": ["被打断的流程", "口头承诺", "模糊责任"],
		"soothing": ["明确的一次性确认", "可核对的凭据"],
		"note": "他不是不信你，是不信自己。",
	},
	"social_withdrawal": {
		"label": "社交回避",
		"baseline_defense_boost": 0.20,
		"social_pull": -0.7,
		"social_effect": -2.5,
		"trigger_topics": ["被点名", "公开场合发言", "强制团建"],
		"soothing": ["小规模接触", "书面沟通"]
		,
		"note": "人多的时候他不在，人少的时候他才在。",
	},
	"emotional_dysregulation": {
		"label": "情绪失调",
		"baseline_defense_boost": 0.45,
		"social_pull": 0.3,
		"social_effect": -3.0,
		"trigger_topics": ["被忽视", "关系变动", "模糊承诺"],
		"soothing": ["明确的边界", "不被抛弃的保证"],
		"note": "他靠得越近，伤得越重，然后靠得更近。",
	},
	"somatic_expression": {
		"label": "躯体表达",
		"baseline_defense_boost": 0.30,
		"social_pull": 0.0,
		"social_effect": -1.0,
		"trigger_topics": ["长时间站立", "被质疑", "连续加班"],
		"soothing": ["真实的身体休息", "被相信"],
		"note": "他身上先知道，他心里后知道。",
	},
}

## 障碍层对防御强度的加成
static func disorder_boost(condition_id: String) -> float:
	var p: Dictionary = DISORDER_PROFILES.get(condition_id, {})
	return float(p.get("baseline_defense_boost", 0.0))

## 障碍层的社交倾向
static func social_pull(condition_id: String) -> float:
	var p: Dictionary = DISORDER_PROFILES.get(condition_id, {})
	return float(p.get("social_pull", 0.0))

## 障碍层的社交效果
static func social_effect(condition_id: String) -> float:
	var p: Dictionary = DISORDER_PROFILES.get(condition_id, {})
	return float(p.get("social_effect", 0.0))

## ─────────── 两层交互 ───────────

## 给定障碍，某个防御的最终强度
## 平行两层：障碍不改「有没有这个防御」，只改「这个防御有多强」
static func effective_defense_intensity(person: Dictionary, defense_id: String) -> float:
	var st: Dictionary = person.get("defense_state", {})
	var active: Dictionary = st.get("active", {})
	if not active.has(defense_id):
		return 0.0
	var base := float((active[defense_id] as Dictionary).get("intensity", 0.0))
	var cond := str((person.get("psyche", {}) as Dictionary).get("condition_id", ""))
	var boost := disorder_boost(cond)
	# 障碍加成：不是简单相加，是「更容易被推到高强度」
	var boosted := base + (1.0 - base) * boost * 0.5
	return snappedf(clampf(boosted, 0.0, 1.5), 0.01)

## 障碍 × 防御的交互矩阵：哪些组合特别常见、哪些冲突
const INTERACTIONS := [
	{"disorder": "hypervigilance", "defenses": ["scanning", "checking"], "coherence": 1.0,
	 "note": "警觉的人自然会长出扫描与检查。"},
	{"disorder": "dissociation", "defenses": ["numbing", "distancing"], "coherence": 1.0,
	 "note": "解离的人用情感隔离与疏离把自己移开。"},
	{"disorder": "affective_numbing", "defenses": ["numbing", "intellectualizing"], "coherence": 0.9,
	 "note": "麻木的人把感受说成分析。"},
	{"disorder": "intrusive_memory", "defenses": ["avoidance", "distancing"], "coherence": 1.0,
	 "note": "侵入的记忆靠回避与疏离挡住。"},
	{"disorder": "compulsive_checking", "defenses": ["checking", "intellectualizing"], "coherence": 0.9,
	 "note": "检查是行为，理智化是解释。"},
	{"disorder": "social_withdrawal", "defenses": ["avoidance", "distancing"], "coherence": 1.0,
	 "note": "回避社交，疏离自己。"},
	{"disorder": "emotional_dysregulation", "defenses": ["splitting", "projection"], "coherence": 1.0,
	 "note": "分裂与投射是情绪失调的典型配对。"},
	{"disorder": "somatic_expression", "defenses": ["somatizing", "denial"], "coherence": 1.0,
	 "note": "身上疼，但不承认是心里的事。"},
]

## 检查某人的障碍-防御组合是否自洽
static func check_coherence(person: Dictionary) -> Dictionary:
	var cond := str((person.get("psyche", {}) as Dictionary).get("condition_id", ""))
	var st: Dictionary = person.get("defense_state", {})
	var active: Dictionary = st.get("active", {})
	var active_ids: Array = active.keys()
	var best := 0.0
	var note := ""
	var matched: Array = []
	for inter in INTERACTIONS:
		if str(inter.disorder) != cond:
			continue
		for did in active_ids:
			if (inter.defenses as Array).has(str(did)):
				best = maxf(best, float(inter.coherence))
				note = str(inter.note)
				matched.append(str(did))
	return {"coherent": best >= 0.7, "score": snappedf(best, 0.01), "matched": matched, "note": note}

## ─────────── 障碍之间的社交动力学 ───────────

## 两个人相处时，障碍层的互相影响
## 同类的会互相理解，也可能互相拖累；互补的会形成依赖
static func disorder_dynamics(a: Dictionary, b: Dictionary) -> Dictionary:
	var ca := str((a.get("psyche", {}) as Dictionary).get("condition_id", ""))
	var cb := str((b.get("psyche", {}) as Dictionary).get("condition_id", ""))
	if ca == "" or cb == "":
		return {"kind": "unknown", "modifier": 0.0, "note": ""}
	if ca == cb:
		# 同类：互相理解但也会互相强化
		return {
			"kind": "same",
			"modifier": 0.15,
			"note": "他们不用解释就懂对方，但也可能一起沉下去。",
			"relation_effect": 0.10,
		}
	# 互补：一个靠近一个远离，可能形成依赖
	var pa := social_pull(ca)
	var pb := social_pull(cb)
	if pa * pb < 0:
		return {
			"kind": "complementary",
			"modifier": 0.10,
			"note": "一个想靠近，一个想退开。可能形成一种奇怪的平衡。",
			"relation_effect": -0.05,
		}
	# 冲突：两个都想靠近但都容易受伤
	if pa > 0.2 and pb > 0.2:
		return {
			"kind": "collision",
			"modifier": 0.25,
			"note": "两个都想被接住，但都接不住对方。",
			"relation_effect": -0.15,
		}
	# 两个都退：平行，不冲突也不靠近
	return {
		"kind": "parallel",
		"modifier": -0.10,
		"note": "各自退开，互不打扰，也互不相助。",
		"relation_effect": 0.0,
	}

## ─────────── 障碍层面的应对 ───────────

## 不只是应对防御，还要应对障碍本身
## 返回：环境调整 / 沟通方式 / 不要做的事
static func disorder_accommodations(condition_id: String) -> Dictionary:
	var p: Dictionary = DISORDER_PROFILES.get(condition_id, {})
	if p.is_empty():
		return {}
	return {
		"label": str(p.label),
		"soothing": p.get("soothing", []),
		"triggers": p.get("trigger_topics", []),
		"note": str(p.note),
		"environment": _environment_for(condition_id),
		"communication": _communication_for(condition_id),
		"avoid": _avoid_for(condition_id),
	}

static func _environment_for(condition_id: String) -> Array:
	var map := {
		"hypervigilance": ["能看到两个出口的座位", "可预期的换班时间", "不在背后走动"],
		"dissociation": ["安静的小房间", "不需要同时处理多件事", "可以暂停的过渡"],
		"affective_numbing": ["低刺激的空间", "不需要表演情绪"],
		"intrusive_memory": ["可绕开的路线", "没有特定气味的房间"],
		"compulsive_checking": ["可锁的柜子", "明确的交接清单"],
		"social_withdrawal": ["单人工作位", "书面沟通渠道"],
		"emotional_dysregulation": ["明确的边界", "可预期的关系"],
		"somatic_expression": ["可坐下的岗位", "真实的休息时间"],
	}
	return map.get(condition_id, [])

static func _communication_for(condition_id: String) -> Array:
	var map := {
		"hypervigilance": ["提前告知变化", "说话时站在侧面", "不用突然的动作"],
		"dissociation": ["一次只说一件事", "给时间回过神", "不追问刚才"],
		"affective_numbing": ["不要求表态", "用具体的事开头"],
		"intrusive_memory": ["不追问细节", "允许他不说"],
		"compulsive_checking": ["给书面确认", "一次说清"],
		"social_withdrawal": ["一对一说", "用文字"],
		"emotional_dysregulation": ["说清楚边界", "不模糊承诺"],
		"somatic_expression": ["相信他说的疼", "不质疑"],
	}
	return map.get(condition_id, [])

static func _avoid_for(condition_id: String) -> Array:
	var map := {
		"hypervigilance": ["从背后靠近", "突然改计划"],
		"dissociation": ["连续打断", "要求回忆"],
		"affective_numbing": ["逼他表态", "当众比较"],
		"intrusive_memory": ["逼他面对", "追问细节"],
		"compulsive_checking": ["催他", "说他多疑"],
		"social_withdrawal": ["当众点名", "强制团建"],
		"emotional_dysregulation": ["冷处理", "模糊承诺"],
		"somatic_expression": ["说他装病", "质疑"],
	}
	return map.get(condition_id, [])

## ─────────── 完整画像 ───────────

## 给一个人生成完整的「障碍 × 防御 × 社交」画像
static func full_profile(person: Dictionary) -> Dictionary:
	var cond := str((person.get("psyche", {}) as Dictionary).get("condition_id", ""))
	var st: Dictionary = person.get("defense_state", {})
	var active: Dictionary = st.get("active", {})
	var defenses: Array = []
	var de = DEF.new()
	de.setup()
	for did in active:
		var d: Dictionary = de.get_defense(str(did))
		defenses.append({
			"id": str(did),
			"label": str(d.get("label", did)),
			"base_intensity": float((active[did] as Dictionary).get("intensity", 0.0)),
			"effective_intensity": effective_defense_intensity(person, str(did)),
		})
	var acc: Dictionary = disorder_accommodations(cond)
	return {
		"disorder": {"id": cond, "label": str(acc.get("label", "")), "note": str(acc.get("note", ""))},
		"defenses": defenses,
		"social_pull": social_pull(cond),
		"coherence": check_coherence(person),
		"accommodations": acc,
	}