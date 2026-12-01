extends RefCounted
## 经济 / 生存 / 经营 三链路的计算核心。
##
## 设计目标：让这三条链路真正咬合，而不是三套独立的数字。
##
## 负反馈环：
##   经济压力 → 配给减少 → 生存压力 → 疲劳/短缺上升
##   → 防御触发 → 协作失败 → 产出下降 → 经济更差
##
## 正反馈修复：
##   有效应对 → 协作改善 → 产出上升 → 库存改善
##   → 生存压力下降 → 防御强度下降

## ─────────── 经济 ───────────

## 资源分类
const ECON_CATEGORIES := {
	"raw": {"label": "原料", "items": ["raw_food"]},
	"processed": {"label": "加工品", "items": ["processed_food", "food"]},
	"industrial": {"label": "工业件", "items": ["parts", "tool"]},
	"consumable": {"label": "耗材", "items": ["filter"]},
}

## 加工配方：投入 → 产出，耗时，技能要求
const RECIPES := [
	{
		"id": "cook_meal",
		"label": "做一顿饭",
		"input": {"raw_food": 2},
		"output": {"processed_food": 3},
		"hours": 1.0,
		"skill": "ration",
		"skill_min": 20.0,
		"note": "生食材变成能直接吃的。生手会做坏一部分。",
	},
	{
		"id": "purify_water",
		"label": "净水",
		"input": {"filter": 1},
		"output": {"water": 4},
		"hours": 0.5,
		"skill": "water",
		"skill_min": 15.0,
		"note": "一份滤材换四份水。滤材断了，水就断了。",
	},
	{
		"id": "repair_tool",
		"label": "修工具",
		"input": {"parts": 2},
		"output": {"tool": 1},
		"hours": 1.5,
		"skill": "maintenance",
		"skill_min": 30.0,
		"note": "两个零件换一件能用的工具。",
	},
	{
		"id": "make_filter",
		"label": "做滤材",
		"input": {"parts": 1, "raw_food": 1},
		"output": {"filter": 2},
		"hours": 2.0,
		"skill": "maintenance",
		"skill_min": 45.0,
		"note": "用零件和一点有机物做简易滤材。只有老手能稳定做出来。",
	},
]

## 消耗速率（每人每段）
const CONSUMPTION := {
	"food": 1.0,
	"water": 1.0,
	"filter": 0.15,
}

## 计算一次加工
## skills: 角色技能表；stock: 当前库存
static func craft(recipe_id: String, skills: Dictionary, stock: Dictionary, worker_count: int = 1) -> Dictionary:
	var recipe: Dictionary = {}
	for r in RECIPES:
		if str(r.id) == recipe_id:
			recipe = r
			break
	if recipe.is_empty():
		return {"ok": false, "reason": "unknown_recipe"}
	# 检查投入
	var input: Dictionary = recipe.input
	for k in input:
		if int(stock.get(k, 0)) < int(input[k]):
			return {"ok": false, "reason": "insufficient_%s" % k, "need": int(input[k]), "have": int(stock.get(k, 0))}
	# 技能判定
	var prof := 0.0
	var skill_id := str(recipe.skill)
	if skills.has(skill_id):
		prof = float(skills[skill_id].get("proficiency", 0.0))
	if prof < float(recipe.skill_min):
		return {"ok": false, "reason": "skill_too_low", "need": float(recipe.skill_min), "have": prof}
	# 产出：熟练度决定成品率
	var yield_rate := clampf(0.55 + prof / 100.0 * 0.45, 0.55, 1.0)
	var output: Dictionary = {}
	for k in recipe.output:
		var base := int(recipe.output[k]) * worker_count
		output[k] = maxi(1, int(round(float(base) * yield_rate)))
	var hours := float(recipe.hours) / maxf(1.0, float(worker_count))
	return {
		"ok": true,
		"recipe": recipe_id,
		"label": str(recipe.label),
		"input": input.duplicate(),
		"output": output,
		"yield_rate": snappedf(yield_rate, 0.01),
		"hours": snappedf(hours, 0.1),
		"skill_used": prof,
		"note": str(recipe.note),
	}

## 一段的消耗
static func consume_segment(population: int, stock: Dictionary, hours: float = 6.0) -> Dictionary:
	var out := {"consumed": {}, "shortfall": {}}
	for k in CONSUMPTION:
		var need := int(ceil(float(CONSUMPTION[k]) * float(population) * (hours / 6.0)))
		var have := int(stock.get(k, 0))
		var take := mini(need, have)
		out.consumed[k] = take
		out.shortfall[k] = maxi(0, need - have)
	return out

## 经济健康度：库存能撑几段
static func runway(stock: Dictionary, population: int) -> Dictionary:
	var out := {}
	for k in CONSUMPTION:
		var per_seg := float(CONSUMPTION[k]) * float(population)
		if per_seg <= 0.0:
			out[k] = 999
		else:
			out[k] = int(floor(float(stock.get(k, 0)) / per_seg))
	return out

## ─────────── 生存 ───────────

## 需求层级（马斯洛式，但可计算）
const NEED_TIERS := [
	{"id": "physiological", "label": "生理", "items": ["food", "water"], "weight": 1.0,
	 "deprived_effect": "健康和体力直接下降"},
	{"id": "rest", "label": "休息", "items": ["rest_hours"], "weight": 0.8,
	 "deprived_effect": "疲劳累积，失误率上升"},
	{"id": "safety", "label": "安全", "items": ["shelter", "predictability"], "weight": 0.6,
	 "deprived_effect": "防御强度上升，协作变差"},
	{"id": "social", "label": "社交", "items": ["contact", "recognition"], "weight": 0.5,
	 "deprived_effect": "孤立感累积，信任下降"},
]

## 计算一个人的需求满足度
## person: 角色字典；stock: 库存；context: {rest_hours, safety, contact}
static func need_satisfaction(person: Dictionary, stock: Dictionary, context: Dictionary) -> Dictionary:
	var out: Array = []
	var total := 0.0
	var weight_sum := 0.0
	for tier in NEED_TIERS:
		var satisfied := 0.0
		var items: Array = tier.items
		var count := 0
		for item in items:
			var v := 0.0
			match str(item):
				"food":
					v = clampf(float(stock.get("food", 0)) / 4.0, 0.0, 1.0)
				"water":
					v = clampf(float(stock.get("water", 0)) / 4.0, 0.0, 1.0)
				"rest_hours":
					v = clampf(float(context.get("rest_hours", 0)) / 2.0, 0.0, 1.0)
				"shelter":
					v = clampf(float(context.get("shelter", 1)), 0.0, 1.0)
				"predictability":
					v = clampf(float(context.get("predictability", 1)), 0.0, 1.0)
				"contact":
					v = clampf(float(context.get("contact", 1)), 0.0, 1.0)
				"recognition":
					v = clampf(float(context.get("recognition", 1)), 0.0, 1.0)
			satisfied += v
			count += 1
		var avg := satisfied / maxf(1.0, float(count))
		out.append({
			"tier": str(tier.id),
			"label": str(tier.label),
			"satisfaction": snappedf(avg, 0.01),
			"deprived": avg < 0.5,
			"effect": str(tier.deprived_effect),
		})
		total += avg * float(tier.weight)
		weight_sum += float(tier.weight)
	var overall := total / maxf(1.0, weight_sum)
	return {
		"tiers": out,
		"overall": snappedf(clampf(overall, 0.0, 1.0), 0.01),
		"critical": overall < 0.35,
	}

## 生存压力 → 防御强度加成
## 需求越不满足，防御越强
static func stress_to_defense_boost(need_result: Dictionary) -> float:
	var overall := float(need_result.get("overall", 1.0))
	return snappedf(clampf((1.0 - overall) * 1.2, 0.0, 1.0), 0.01)

## ─────────── 经营 ───────────

## 班次 KPI
const KPI_DEFS := [
	{"id": "survival_rate", "label": "存活率", "target": 0.75, "weight": 0.30},
	{"id": "stock_health", "label": "库存健康", "target": 0.50, "weight": 0.25},
	{"id": "output", "label": "产出完成", "target": 0.70, "weight": 0.20},
	{"id": "cooperation", "label": "协作质量", "target": 0.60, "weight": 0.15},
	{"id": "traceability", "label": "账目可追溯", "target": 0.90, "weight": 0.10},
]

## 计算一段的经营评分
static func evaluate_segment(stats: Dictionary) -> Dictionary:
	var out: Array = []
	var score := 0.0
	for kpi in KPI_DEFS:
		var kid := str(kpi.id)
		var target := float(kpi.target)
		var actual := float(stats.get(kid, 0.0))
		var ratio := clampf(actual / maxf(0.01, target), 0.0, 1.2)
		var met := actual >= target
		out.append({
			"id": kid,
			"label": str(kpi.label),
			"target": target,
			"actual": snappedf(actual, 0.01),
			"ratio": snappedf(ratio, 0.01),
			"met": met,
		})
		score += ratio * float(kpi.weight)
	return {
		"kpis": out,
		"score": snappedf(clampf(score, 0.0, 1.2), 0.01),
		"grade": _grade(score),
	}

static func _grade(score: float) -> String:
	if score >= 0.95:
		return "达标"
	elif score >= 0.75:
		return "勉强"
	elif score >= 0.55:
		return "吃紧"
	else:
		return "失守"

## ─────────── 三链路咬合 ───────────

## 一段的完整链路推演
## 返回每个环节的实际数值，可追溯
static func simulate_segment(state: Dictionary) -> Dictionary:
	var stock: Dictionary = state.get("stock", {})
	var population: int = int(state.get("population", 8))
	var rest_hours: float = float(state.get("rest_hours", 1.0))
	var avg_skill: float = float(state.get("avg_skill", 40.0))
	var cooperation_quality: float = float(state.get("cooperation_quality", 0.7))

	# ① 经济：消耗
	var cons: Dictionary = consume_segment(population, stock)
	var stock_after := stock.duplicate()
	for k in cons.consumed:
		stock_after[k] = int(stock_after.get(k, 0)) - int(cons.consumed[k])

	# ② 生存：需求满足
	var need: Dictionary = need_satisfaction({}, stock_after,
		{"rest_hours": rest_hours, "shelter": 1.0, "predictability": 0.8,
		 "contact": cooperation_quality, "recognition": 0.6})

	# ③ 防御：压力加成
	var defense_boost: float = stress_to_defense_boost(need)

	# ④ 协作：防御阻碍
	var coop_effective: float = clampf(cooperation_quality * (1.0 - defense_boost * 0.45), 0.05, 1.0)

	# ⑤ 产出：技能 × 协作
	var output_ratio: float = clampf(avg_skill / 100.0 * 0.6 + coop_effective * 0.4, 0.0, 1.2)

	# ⑥ 经营：评分
	var survival_rate: float = clampf(float(stock_after.get("food", 0)) / maxf(1.0, float(population)) * 0.5
		+ float(stock_after.get("water", 0)) / maxf(1.0, float(population)) * 0.5, 0.0, 1.0)
	var stock_health: float = 0.0
	var kinds := 0
	for k in CONSUMPTION:
		if float(stock_after.get(k, 0)) > 0.0:
			stock_health += clampf(float(stock_after[k]) / float(population) / 3.0, 0.0, 1.0)
			kinds += 1
	stock_health = stock_health / maxf(1.0, float(CONSUMPTION.size()))
	var eval_result: Dictionary = evaluate_segment({
		"survival_rate": survival_rate,
		"stock_health": stock_health,
		"output": output_ratio,
		"cooperation": coop_effective,
		"traceability": float(state.get("traceability", 0.9)),
	})

	return {
		"ok": true,
		"chain": {
			"economy": {"consumed": cons.consumed, "shortfall": cons.shortfall, "stock_after": stock_after},
			"survival": {"overall": need.overall, "critical": need.critical, "tiers": need.tiers},
			"defense": {"boost": defense_boost},
			"cooperation": {"effective": snappedf(coop_effective, 0.01)},
			"output": {"ratio": snappedf(output_ratio, 0.01)},
			"management": {"score": eval_result.score, "grade": eval_result.grade, "kpis": eval_result.kpis},
		},
		"runway": runway(stock_after, population),
		"feedback_loop": _describe_loop(cons, need, defense_boost, coop_effective, output_ratio),
	}

static func _describe_loop(cons: Dictionary, need: Dictionary, boost: float, coop: float, output: float) -> Array:
	var out: Array = []
	var short := 0
	for k in cons.shortfall:
		short += int(cons.shortfall[k])
	if short > 0:
		out.append("库存短缺 %d 单位 → 生存压力上升" % short)
	if float(need.overall) < 0.5:
		out.append("需求满足 %.0f%% → 防御强度 +%.0f%%" % [float(need.overall) * 100.0, boost * 100.0])
	if coop < 0.6:
		out.append("协作效率 %.0f%% → 产出受限" % (coop * 100.0))
	if output < 0.5:
		out.append("产出 %.0f%% → 下段库存更差" % (output * 100.0))
	if out.is_empty():
		out.append("链路稳定，无恶化信号")
	return out