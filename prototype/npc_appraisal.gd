extends RefCounted
## 环境 → 评价 → 状态 → 目标：把"设施发生了什么"转成"这个人会怎么变"。
##
## 设计要点（用户确认）：
##   · 评价六维：威胁 / 损失 / 不公 / 可控性 / 羞耻 / 认同与主体感
##     —— 后两维是这批病人的病灶，也是**触发防御机制的点**
##   · 环境不直接改状态，先变成评价；同一环境事实在不同人身上
##     经过病类与防御的折扣后，落成不同的状态变化
##   · 新增两轴：despair（绝望）/ meaning（意义感）
##   · 目标两层：long（长期诉求）+ current（本节要做的）
##   · 阈值立即触发：越过阈值当场重算，不等段末
##   · 信息迷雾：状态与目标变了也不自动可见，要玩家去谈才知道

const THRESHOLDS := {
	"pollution": 55,
	"reliability": 30,
	"water": 2,
	"food": 2,
	"crowd": 3,
}

## 病类 → 哪一维被放大。簇来自 conditions.json 的 24 类归并。
const CLUSTER_GAIN := {
	"alert": {"threat": 1.6, "injustice": 1.1, "control": 0.8},
	"intrusion": {"threat": 1.4, "shame": 1.2},
	"dissociation": {"threat": 1.1, "recognition": 1.3, "control": 0.7},
	"compulsion": {"control": 1.6, "injustice": 1.2},
	"avoidance": {"shame": 1.6, "recognition": 1.4},
	"dysregulation": {"injustice": 1.7, "threat": 1.2},
	"attachment": {"recognition": 1.7, "threat": 1.3},
	"depletion": {"control": 0.6, "meaning": 1.6},
}

## 防御机制 → 把评价折成状态时的折扣（否认压住不公，合理化压住羞耻…）
const DEFENCE_DAMP := {
	"denial": {"threat": 0.7, "shame": 0.8},
	"rationalization": {"injustice": 0.7, "shame": 0.6},
	"projection": {"injustice": 1.3, "shame": 0.7},
	"displacement": {"threat": 1.2},
	"reaction": {"recognition": 1.3},
	"avoidance": {"threat": 0.8, "recognition": 0.9},
}


## 环境事实 → 六维评价（0..1）。env 缺项按中性处理。
static func evaluate(env: Dictionary, cluster: String = "avoidance",
		defences: Array = []) -> Dictionary:
	var poll := float(env.get("pollution", 0)) / 100.0
	var rel := 1.0 - clampf(float(env.get("reliability", 100)) / 100.0, 0.0, 1.0)
	var water := clampf(1.0 - float(env.get("water", 9)) / 6.0, 0.0, 1.0)
	var food := clampf(1.0 - float(env.get("food", 9)) / 6.0, 0.0, 1.0)
	var crowd := clampf((float(env.get("crowd", 1)) - 1.0) / 3.0, 0.0, 1.0)
	var recent_death := 1.0 if bool(env.get("recent_death", false)) else 0.0
	var overrule := 1.0 if bool(env.get("overruled", false)) else 0.0
	var shortage := maxf(water, food)

	var ap := {
		"threat": clampf(0.45 * poll + 0.35 * rel + 0.20 * shortage + 0.30 * recent_death, 0.0, 1.0),
		"loss": clampf(0.60 * shortage + 0.40 * recent_death, 0.0, 1.0),
		"injustice": clampf(0.55 * overrule + 0.30 * shortage + 0.15 * crowd, 0.0, 1.0),
		"control": clampf(0.50 * rel + 0.30 * shortage + 0.20 * crowd, 0.0, 1.0),
		"shame": clampf(0.70 * overrule + 0.30 * crowd, 0.0, 1.0),
		"recognition": clampf(0.50 * crowd + 0.50 * overrule, 0.0, 1.0),
	}

	var gain: Dictionary = CLUSTER_GAIN.get(cluster, {})
	for k in ap.keys():
		var g := float(gain.get(k, 1.0))
		ap[k] = clampf(float(ap[k]) * g, 0.0, 1.0)
	for d in defences:
		var dd := str(d)
		var damp: Dictionary = DEFENCE_DAMP.get(dd, {})
		for k2 in damp.keys():
			ap[k2] = clampf(float(ap[k2]) * float(damp[k2]), 0.0, 1.0)
	return ap


## 评价 → 状态变化量。返回增量字典，不直接改 actor。
static func deltas(ap: Dictionary) -> Dictionary:
	return {
		"anger": int(round(30.0 * float(ap["injustice"])
			+ 18.0 * float(ap["shame"]) + 12.0 * float(ap["threat"]))),
		"trust": -int(round(24.0 * float(ap["injustice"])
			+ 20.0 * float(ap["shame"]) + 10.0 * float(ap["threat"]))),
		"despair": int(round(26.0 * float(ap["control"])
			+ 20.0 * float(ap["loss"]) + 14.0 * float(ap["recognition"]))),
		"meaning": -int(round(22.0 * float(ap["recognition"])
			+ 16.0 * float(ap["shame"]) + 12.0 * float(ap["loss"]))),
		"privacy": -int(round(18.0 * float(ap["threat"]))),
		"wellness": -int(round(14.0 * float(ap["threat"]) + 10.0 * float(ap["loss"]))),
	}


## 目标重写：长期诉求按簇固定，本节目标按"最强评价维"轮换
const LONG_GOAL := {
	"alert": "别让人看出我在防着谁",
	"intrusion": "把那件事压下去",
	"dissociation": "别让自己散掉",
	"compulsion": "让一切都在记录里对得上",
	"avoidance": "别被点到名字",
	"dysregulation": "别让人觉得我有问题",
	"attachment": "别被留在这里",
	"depletion": "别再指望我",
}

const CURRENT_BY_AXIS := {
	"threat": ["先保住自己的那一份", "别让人靠近我睡的地方", "把能用的先收起来"],
	"loss": ["把少掉的那份补回来", "问清楚是谁动了配给", "先囤一点再说"],
	"injustice": ["让该负责的人开口", "把这件事记下来当证据", "凭什么只问我"],
	"control": ["先把水弄回来", "找个人一起做", "把手上这点做完"],
	"shame": ["别让人当场纠正我", "先不说话了", "把错的那页翻过去"],
	"recognition": ["让人听见我说话", "证明这班不是白干的", "别当我不存在"],
}


static func dominant_axis(ap: Dictionary) -> String:
	var best := "threat"
	var v := -1.0
	for k in ap.keys():
		if float(ap[k]) > v:
			v = float(ap[k])
			best = str(k)
	return best


## 重写目标。seed 决定同轴多句里的轮换，保证同一角色不会永远同一句。
static func rewrite_goal(cluster: String, ap: Dictionary, seed_text: String) -> Dictionary:
	var axis := dominant_axis(ap)
	var pool: Array = CURRENT_BY_AXIS.get(axis, ["先看看再说"])
	var cur := str(pool[absi(seed_text.hash()) % pool.size()])
	return {
		"long": str(LONG_GOAL.get(cluster, "维持现状")),
		"current": cur,
		"axis": axis,
	}


## 阈值触发：任一环境量越过阈值就当场重算
static func should_trigger(env: Dictionary) -> bool:
	return int(env.get("pollution", 0)) >= int(THRESHOLDS["pollution"]) \
		or int(env.get("reliability", 100)) <= int(THRESHOLDS["reliability"]) \
		or int(env.get("water", 9)) <= int(THRESHOLDS["water"]) \
		or int(env.get("food", 9)) <= int(THRESHOLDS["food"]) \
		or int(env.get("crowd", 1)) >= int(THRESHOLDS["crowd"]) \
		or bool(env.get("recent_death", false))


## 信息迷雾：状态与目标变了，玩家并不知道。谈一次才可能看见。
static func reveal(actor: Dictionary, understanding: float) -> Dictionary:
	var shadow := float(actor.get("shadow", 0.0))
	var shown := understanding >= shadow + 0.25
	return {
		"goal_visible": shown,
		"long_visible": understanding >= 0.70,
		"hint": "" if shown else "他现在的样子和上次不太一样，但说不清哪里不一样。",
	}
