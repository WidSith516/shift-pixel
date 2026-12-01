extends RefCounted
## 主观视角层：玩家看到的不是客观数值，而是"管理者对这名病人的判断"。
##
## 用户确认的规则：**先不可靠，随了解加深改观**；目的不是维持良序，
## 而是理解这些人的精神世界并做社会化功能改造。
##
## 了解度 understanding 0..1：
##   0.00–0.34  只读得出"状态"，读不出原因
##   0.35–0.69  能猜出一种防御在起作用，但没有数值
##   0.70–1.00  能读出诊断与各层防御的强度（仍可能被否认掩盖）
##
## 关键约束：低了解度**绝不允许泄漏数值**；同一角色在不同了解度下
## 必须给出不同判断（"改观"必须可观测）。

const TIER_VAGUE := 0.35
const TIER_NAMED := 0.70

## 模糊印象：按角色当前状态挑一句，不带诊断
const IMPRESSIONS := [
	"他不太想说话",
	"他在等你先开口",
	"他看起来比上次更累",
	"他很配合，配合得有点太快",
	"他一直在看门口",
	"他把手缩进袖子里",
]

const DEFENSE_HINTS := {
	"denial": "像是在否认什么",
	"rationalization": "一直在给理由",
	"projection": "把问题说成别人的",
	"displacement": "火气发在别处",
	"reaction": "反应和说的正好相反",
	"avoidance": "在避开这个话题",
}


func _stable_index(seed_text: String, n: int) -> int:
	if n <= 0:
		return 0
	return absi(seed_text.hash()) % n


## 判断：返回 {tier, label, confidence, reveals}
## reveals 为空表示玩家拿不到任何客观信息
func observe(actor: Dictionary, understanding: float, defenses: Array = []) -> Dictionary:
	var u := clampf(understanding, 0.0, 1.0)
	var nm := str(actor.get("name", ""))
	var id := str(actor.get("id", ""))

	if u < TIER_VAGUE:
		var pick: String = IMPRESSIONS[_stable_index(id + nm, IMPRESSIONS.size())]
		return {"tier": 0, "label": pick, "confidence": 0.2,
			"reveals": {}, "understanding": u}

	if u < TIER_NAMED:
		# 能看出"有一种防御在起作用"，但说不出全部，也没有数值
		if defenses.is_empty():
			return {"tier": 1, "label": "说不上来，只是觉得他在绕",
				"confidence": 0.4, "reveals": {}, "understanding": u}
		var top: Dictionary = defenses[0]
		var hint := str(DEFENSE_HINTS.get(str(top["id"]), "有一点说不通的地方"))
		return {"tier": 1, "label": "他%s" % hint, "confidence": 0.55,
			"reveals": {"defense_hint": str(top["id"])}, "understanding": u}

	# 高了解度：给诊断 + 各层强度，但仍可能被最强的那层掩盖
	var shown: Array = []
	for d in defenses:
		var dd: Dictionary = d
		shown.append({"id": str(dd["id"]), "label": str(dd["label"]),
			"weight": float(dd["weight"])})
	return {
		"tier": 2,
		"label": "%s（%s），主要在用%s" % [
			str(actor.get("diagnosis", "未诊断")), nm,
			str((defenses[0] as Dictionary).get("label", "—")) if not defenses.is_empty() else "克制"],
		"confidence": 0.85,
		"reveals": {"diagnosis": str(actor.get("diagnosis", "未诊断")),
			"defenses": shown},
		"understanding": u,
	}


## 了解度怎么涨：一次有效沟通/一份证据。返回新的了解度。
func learn(current: float, gain: float = 0.18, cap: float = 0.95) -> float:
	return clampf(current + maxf(0.0, gain), 0.0, cap)


## 改观判定：跨过阈值时给出"你对他的看法变了"的提示，空字符串表示没变。
func shift_note(before: float, after: float, name: String) -> String:
	if before < TIER_VAGUE and after >= TIER_VAGUE:
		return "你对%s的判断具体了一些。" % name
	if before < TIER_NAMED and after >= TIER_NAMED:
		return "你开始看得懂%s在做什么了。" % name
	if before >= TIER_NAMED and after < TIER_NAMED:
		return "你对%s又说不准了。" % name
	return ""


## 行为化判断：不报数值，只写"看到的动作"。tier 只影响说得多细，
## 而玩家看到的永远是行为描述，不是百分比。
const OBSERVE_LINES := {
	"denial": ["他回答问题前会先停一下", "他一直在整理袖口", "他说得很顺，像背过"],
	"rationalization": ["他一条一条给你理由", "他会主动补充细节", "他把过程重讲了一遍"],
	"projection": ["他说着说着就提到别人", "他会先看你的反应", "他说话时手往外指"],
	"displacement": ["他盯着桌上的划痕", "他的呼吸比刚才重", "他把笔放下又拿起来"],
	"reaction": ["他一直在笑", "他说没关系，语气很轻", "他点头点得比需要的多"],
	"avoidance": ["他一直在看门口", "他把话题转到排班上", "他起身去倒水"],
}

const POSTURE := {
	"high_fatigue": ["他坐得很低，说话间隔变长", "他揉了一下眼睛才开口"],
	"sick": ["他偶尔会清一下嗓子", "他说话时避开正脸"],
	"angry": ["他的手指在桌面上敲", "他把椅子往后挪了一点"],
}


func behaviour_note(actor: Dictionary, ai_state: Dictionary,
		understanding: float, stack: Array = []) -> Dictionary:
	var u := clampf(understanding, 0.0, 1.0)
	var pool: Array = []
	if not stack.is_empty():
		var top := str((stack[0] as Dictionary)["id"])
		pool = (OBSERVE_LINES.get(top, []) as Array).duplicate()
	if int(ai_state.get("fatigue", 0)) >= 55:
		pool += POSTURE["high_fatigue"]
	if bool(ai_state.get("sick", false)):
		pool += POSTURE["sick"]
	if int(ai_state.get("anger", 0)) >= 50:
		pool += POSTURE["angry"]
	if pool.is_empty():
		return {"line": "他没有明显的动作", "tier": 0, "named": false}
	var idx: int = absi((str(actor.get("id", "")) + str(pool.size())).hash()) % pool.size()
	var line := str(pool[idx])
	var named := u >= TIER_NAMED and not stack.is_empty()
	if named:
		line = "%s——像是在用%s。" % [line, str((stack[0] as Dictionary)["label"])]
	return {"line": line, "tier": int(u / TIER_VAGUE) if u < TIER_VAGUE else
		(1 if u < TIER_NAMED else 2), "named": named}
