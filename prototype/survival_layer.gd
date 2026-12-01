extends RefCounted
## SHIFT 生存层：把 resource_system 接入 sim 的「登记库存 / 实际库存 / 生存压力 / 死亡追因」。
##
## 关键设计（对齐 SHIFT_空间骨架与生存资源规格_v1.0.md）：
##  - 主流程看到的库存 = 登记量（registered），不是实际量
##  - 实际量可能更少（藏匿、未登记取用），差额本身是信息
##  - 短缺会累积生存压力；压力越过阈值会致病，病重会死
##  - 每例死亡都带 cause_chain，可回溯到「哪一段、哪个环节、谁的决定」
const RES = preload("res://resource_system.gd")

const CARRY_CAPACITY_KG := 8.0
const WELLNESS_MAX := 100
const WELLNESS_SICK := 45
const WELLNESS_CRITICAL := 18
const DEATH_AT := 0

## 每段（约 6 小时）每名居民的生存需求
const NEED_FOOD_PER_SEGMENT := 1
const NEED_WATER_PER_SEGMENT := 1

var resource
var seed_text := 0

func setup(world_seed: int, manifest: Dictionary) -> void:
	seed_text = world_seed
	resource = RES.new()
	resource.setup(world_seed)
	resource.seed_from_manifest(manifest)

func apply_starting_supplies(manifest: Dictionary, supplies: Dictionary) -> bool:
	if resource == null:
		return false
	return resource.seed_starting_totals(manifest, supplies)

func deliver_to_resident(food_need: int = 1, water_need: int = 1) -> Dictionary:
	if resource == null:
		return {"food": 0, "water": 0}
	var food := _draw_for("food", "processed_food", food_need)
	var water := _draw_water(water_need)
	return {"food": food, "water": water}

func add_units(kind: String, amount: int) -> void:
	if resource != null:
		resource.add_units(kind, amount)

func consume_units(kind: String, amount: int) -> int:
	if resource == null or amount <= 0:
		return 0
	return int(resource.consume(kind, amount).get("taken", 0))

func resource_totals() -> Dictionary:
	return resource.actual_totals() if resource != null else {}

func stocks_visible() -> Dictionary:
	## 主流程/UI 应该看这个：登记量
	return resource.registered_totals()

func stocks_actual() -> Dictionary:
	return resource.actual_totals()

func disconnect_report() -> Dictionary:
	return resource.discrepancy()

func resident_survival_init(p: Dictionary) -> void:
	if not p.has("wellness"):
		p["wellness"] = WELLNESS_MAX
	if not p.has("sick"):
		p["sick"] = false
	if not p.has("dead"):
		p["dead"] = false
	if not p.has("death_record"):
		p["death_record"] = {}
	if not p.has("shortage_streak"):
		p["shortage_streak"] = 0

## 一段的生存结算：吃、喝、病情推进、可能的死亡
## 返回结构化结果，包含所有可追溯的环节
func settle_segment(residents: Array, hours: float, board: Dictionary, deliveries: Dictionary = {}) -> Dictionary:
	resource.tick(hours)
	var outcomes: Array = []
	var deaths: Array = []
	for p in residents:
		if bool(p.get("dead", false)):
			continue
		resident_survival_init(p)
		var chain: Array = []
		var delivery: Dictionary = deliveries.get(str(p.get("id", "")), {})
		var food_got: int
		var water_got: int
		if deliveries.has(str(p.get("id", ""))):
			food_got = int(delivery.get("food", 0))
			water_got = int(delivery.get("water", 0))
		else:
			food_got = _draw_for("food", "processed_food", NEED_FOOD_PER_SEGMENT)
			water_got = _draw_water(NEED_WATER_PER_SEGMENT)
		var food_need := NEED_FOOD_PER_SEGMENT
		chain.append({"stage": "food", "need": food_need, "got": food_got,
			"ok": food_got >= food_need})
		var water_need := NEED_WATER_PER_SEGMENT
		chain.append({"stage": "water", "need": water_need, "got": water_got,
			"ok": water_got >= water_need})
		var shortfall := (food_need - food_got) + (water_need - water_got)
		if shortfall > 0:
			p["shortage_streak"] = int(p.get("shortage_streak", 0)) + shortfall
			p["unmet"] = int(p.get("unmet", 0)) + shortfall
			p["fatigue"] = mini(100, int(p.get("fatigue", 0)) + 6 * shortfall)
			chain.append({"stage": "shortage", "streak": int(p.get("shortage_streak", 0)),
				"cause": _shortage_cause(food_got, water_got, board)})
		else:
			p["shortage_streak"] = maxi(0, int(p.get("shortage_streak", 0)) - 1)
			p["unmet"] = maxi(0, int(p.get("unmet", 0)) - 1)
		# ③ 病情推进
		var wellness := _advance_wellness(p, shortfall, chain)
		p["wellness"] = wellness
		var sick_was := bool(p.get("sick", false))
		p["sick"] = wellness <= WELLNESS_SICK
		if p["sick"] and not sick_was:
			chain.append({"stage": "onset", "wellness": wellness,
				"cause": "持续短缺 + 疲劳累积越过阈值"})
		# ④ 死亡判定（硬死亡，可追溯）：健康归零或以下即死
		if wellness <= DEATH_AT:
			var record := {
				"resident_id": str(p.get("id", "")),
				"resident_name": str(p.get("name", "")),
				"turn": 0,
				"wellness": wellness,
				"cause_chain": chain.duplicate(true),
				"decisive_stage": _decisive_stage(chain),
				"who_decided": _who_decided(chain, board),
			}
			p["dead"] = true
			p["death_record"] = record
			deaths.append(record)
		outcomes.append({
			"resident_id": str(p.get("id", "")),
			"wellness": wellness,
			"sick": bool(p.get("sick", false)),
			"shortage_streak": int(p.get("shortage_streak", 0)),
			"chain": chain,
			"dead": bool(p.get("dead", false)),
		})
	return {"outcomes": outcomes, "deaths": deaths, "hours": hours}

func _draw_for(primary: String, secondary: String, amount: int) -> int:
	var got := 0
	var first: Dictionary = resource.consume(primary, amount)
	got += int(first.get("taken", 0))
	var left := amount - got
	if left > 0:
		var second: Dictionary = resource.consume(secondary, left)
		got += int(second.get("taken", 0))
	return got

func _draw_water(amount: int) -> int:
	var direct: Dictionary = resource.consume("water", amount)
	var got := int(direct.get("taken", 0))
	if got >= amount:
		return got
	var left := amount - got
	# 没有现成清水时，滤材按每件最多净化两份，滤材本身也会被消耗。
	var filter_need := int(ceili(float(left) / 2.0))
	var filters: Dictionary = resource.consume("filter", filter_need)
	got += mini(left, int(filters.get("taken", 0)) * 2)
	return got

func _shortage_cause(food_got: int, water_got: int, board: Dictionary) -> String:
	if water_got <= 0:
		return "净水耗材耗尽，供水无法维持"
	if food_got <= 0:
		if str(board.get("allocation", "")) == "performance":
			return "配给规则按在岗优先，非在岗者被排除在可及份额之外"
		return "库存耗尽，采集/加工未补上缺口"
	return "部分短缺：份量不足或分配顺序造成事实排斥"

func _advance_wellness(p: Dictionary, shortfall: int, chain: Array) -> int:
	var w := int(p.get("wellness", WELLNESS_MAX))
	var fatigue := int(p.get("fatigue", 0))
	# 短缺直接扣，疲劳加重扣
	w -= shortfall * 8
	if shortfall > 0:
		w -= int(fatigue / 12.0)
	# 有病时持续恶化；休息能拉回一点
	if bool(p.get("sick", false)):
		w -= 4
	else:
		w += 2
	# 自愈上限
	w = mini(w, WELLNESS_MAX)
	return clampi(w, -50, WELLNESS_MAX)

func _decisive_stage(chain: Array) -> String:
	var priority := ["food", "water", "shortage", "onset"]
	for stage in priority:
		for c in chain:
			if str(c.get("stage", "")) == stage and not bool(c.get("ok", true)):
				return stage
	for stage in priority:
		for c in chain:
			if str(c.get("stage", "")) == stage:
				return stage
	return "unknown"

func _who_decided(chain: Array, board: Dictionary) -> String:
	for c in chain:
		var cause := str(c.get("cause", ""))
		if cause.contains("配给规则"):
			return "玩家的配给决策（allocation=performance）"
		if cause.contains("耗材"):
			return "维护/采购环节未补充滤材"
		if cause.contains("采集"):
			return "采集与加工排程不足"
	if str(board.get("route", "")) == "standard":
		return "标准窗口 + 采集排程共同造成"
	return "多环节叠加"

## 死亡后的终局叙词：不再宣称「不预设居民全灭」
func death_summary(deaths: Array, total: int) -> Dictionary:
	if deaths.is_empty():
		return {"any_death": false, "count": 0, "text": "本段无死亡；这不等同于条件已经安全。"}
	var names: Array = []
	for d in deaths:
		names.append(str(d.resident_name))
	return {
		"any_death": true,
		"count": deaths.size(),
		"survivors": maxi(0, total - deaths.size()),
		"names": names,
		"text": "%d 名居民死亡（%s）。每例都记录了决定性环节与决策来源。" % [deaths.size(), "、".join(names)],
	}