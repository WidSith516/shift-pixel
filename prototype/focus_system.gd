extends RefCounted
## 当前关注点：把经济、精神与生存压力压成一个可执行的下一步。
## 这里只读 authoritative state，不直接修改世界；UI 用它来解释“现在为什么先看这个”。

const FOCUS_ORDER := ["survival", "mental", "economy", "orientation"]

func snapshot(state: Dictionary, board: Dictionary = {}) -> Dictionary:
	var residents: Array = state.get("residents", [])
	var alive := 0
	var sick := 0
	var dead := 0
	var unmet := int(state.get("unserved", 0))
	var fatigue_sum := 0.0
	var trust_sum := 0.0
	for p in residents:
		if bool(p.get("dead", false)):
			dead += 1
			continue
		alive += 1
		if bool(p.get("sick", false)):
			sick += 1
		unmet += int(p.get("unmet", 0))
		fatigue_sum += float(p.get("fatigue", 0))
		trust_sum += float(p.get("trust", 50))
	var avg_fatigue := fatigue_sum / maxf(1.0, float(alive))
	var avg_trust := trust_sum / maxf(1.0, float(alive))
	var stock: Dictionary = state.get("stock", {})
	var food := int(stock.get("food", 0))
	var water := int(stock.get("water", 0))
	var food_runway := int(floor(float(food) / maxf(1.0, float(alive))))
	var water_runway := int(floor(float(water) / maxf(1.0, float(alive))))
	var pending := _pending_count(state)
	var reliability := int(state.get("reliability", 0))
	var filter := int(stock.get("filter", 0))
	var focus_id := "orientation"
	var priority := 35
	var title := "先建立一条可读的工作链"
	var reason := "先看资源，再看一个人，最后开始一段；高级材料可以稍后再开。"
	var next_action := "查看段初资源"
	var action_id := "resources"
	var metrics := {
		"alive": alive, "sick": sick, "dead": dead, "unmet": unmet,
		"avg_fatigue": int(round(avg_fatigue)),
		"food": food, "water": water, "food_runway": food_runway,
		"water_runway": water_runway, "pending": pending,
		"reliability": reliability, "filter": filter,
	}
	if dead > 0 or sick > 0 or food_runway <= 0 or water_runway <= 0:
		focus_id = "survival"
		priority = 100
		title = "先保住基本供给"
		reason = _survival_reason(food_runway, water_runway, sick, dead, unmet)
		next_action = "打开物资，检查本段缺口"
		action_id = "resources"
	elif food_runway <= 1 or water_runway <= 1 or unmet > 0:
		focus_id = "survival"
		priority = 88
		title = "供给只够撑过眼前"
		reason = _survival_reason(food_runway, water_runway, sick, dead, unmet)
		next_action = "安排配给 / 净水，再开始本段"
		action_id = "resources"
	elif pending > 0 or avg_fatigue >= 70.0:
		focus_id = "mental"
		priority = 76
		title = "先处理人的负荷"
		reason = "事件、疲劳或关系张力正在影响协作；先看一条现场记录，不把行为直接当成动机。"
		next_action = "查看最严重的现场事件"
		action_id = "events"
	elif reliability < 50 or filter <= 1 or int(stock.get("parts", 0)) <= 1:
		focus_id = "economy"
		priority = 68
		title = "先补生产链的瓶颈"
		reason = "设备、滤材或零件接近断点；短期产出会反过来决定下段的食物和水。"
		next_action = "给维护 / 净水安排一个合适的人"
		action_id = "person"
	return {
		"id": focus_id, "priority": priority, "title": title, "reason": reason,
		"next_action": next_action, "action_id": action_id, "metrics": metrics,
		"turn": int(state.get("turn", 0)), "phase": str(state.get("phase", "planning")),
	}

func resource_brief(state: Dictionary) -> Dictionary:
	var residents: Array = state.get("residents", [])
	var alive := 0
	for p in residents:
		if not bool(p.get("dead", false)):
			alive += 1
	var population := maxi(1, alive)
	var stock: Dictionary = state.get("stock", {})
	var food := int(stock.get("food", 0))
	var water := int(stock.get("water", 0))
	var food_need := population
	var water_need := population
	var food_gap := maxi(0, food_need - food)
	var water_gap := maxi(0, water_need - water)
	var food_after_need := food - food_need
	var water_after_need := water - water_need
	var forecast_band := "安全"
	if food_after_need < 0 or water_after_need < 0:
		forecast_band = "本段会短缺"
	elif food_after_need < population or water_after_need < population:
		forecast_band = "下一段需补给"
	return {
		"population": population, "food": food, "water": water,
		"food_need": food_need, "water_need": water_need,
		"food_gap": food_gap, "water_gap": water_gap,
		"food_after_need": food_after_need, "water_after_need": water_after_need,
		"forecast_band": forecast_band,
		"food_runway": int(floor(float(food) / float(population))),
		"water_runway": int(floor(float(water) / float(population))),
		"has_gap": food_gap > 0 or water_gap > 0,
		"headline": _resource_headline(food, water, food_need, water_need),
	}

func _pending_count(state: Dictionary) -> int:
	var systems: Dictionary = state.get("systems", {})
	var emergence: Dictionary = systems.get("emergence", {})
	return (emergence.get("events", []) as Array).size()

func _survival_reason(food_runway: int, water_runway: int, sick: int, dead: int, unmet: int) -> String:
	var parts: Array = []
	if food_runway <= 1:
		parts.append("食物只够 %d 段" % maxi(0, food_runway))
	if water_runway <= 1:
		parts.append("清水只够 %d 段" % maxi(0, water_runway))
	if sick > 0:
		parts.append("%d 人已病弱" % sick)
	if dead > 0:
		parts.append("%d 人已死亡" % dead)
	if unmet > 0:
		parts.append("未满足供给 %d 次" % unmet)
	return "；".join(parts) + "。先处理可逆的供给缺口，再把影响读回到具体的人。"

func _resource_headline(food: int, water: int, food_need: int, water_need: int) -> String:
	if food < food_need and water < water_need:
		return "本段同时缺餐食和清水"
	if food < food_need:
		return "本段餐食不足，优先安排配给"
	if water < water_need:
		return "本段清水不足，优先安排净水"
	return "本段基本供给可覆盖所有在册居民"
