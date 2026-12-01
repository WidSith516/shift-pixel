extends RefCounted
## SHIFT 生存资源系统 v1.0（ItemStack 模型）
##
## 设计要点（来自已对齐规格 SHIFT_空间骨架与生存资源规格_v1.0.md）：
##  - 资源是地图坐标上的物理实体，不是账本数字
##  - 每堆独立新鲜度（逐堆计时变质，环世界式）
##  - 登记量可与实际量不一致（藏匿/未登记取用造成差异）
##  - 采集有携带容量与耗时；路途有风险事件
##  - 死亡可追溯到具体环节

const KIND_PARTS := "parts"
const KIND_FILTER := "filter"
const KIND_TOOL := "tool"
const KIND_FOOD := "food"
const KIND_PROCESSED := "processed_food"
const KIND_RAWFOOD := "raw_food"

const KIND_LABELS := {
	"parts": "零件 / 维修件",
	"filter": "滤材 / 药剂 / 净水耗材",
	"tool": "工具 / 电池 / 耗材",
	"food": "即食餐食",
	"processed_food": "轻工业加工食品",
	"raw_food": "待加工食材",
	"water_untreated": "待处理水",
	"water": "清水",
}

## 变质速率：每小时新鲜度衰减（0–1 小时制）
const SPOIL_RATE := {
	"food": 0.020,
	"processed_food": 0.006,
	"raw_food": 0.045,
	"parts": 0.0,
	"filter": 0.0,
	"tool": 0.0,
}

## 单件重量（kg）与体积（占携带容量的单位）
const ITEM_MASS := {
	"water": 1.0,
	"water_untreated": 1.0,
	"food": 0.6,
	"processed_food": 0.5,
	"raw_food": 1.2,
	"parts": 2.0,
	"filter": 0.8,
	"tool": 1.5,
}

## 房间类型 → 资源投放权重（按房间类型加权 + Seed 随机）
const ROOM_DROP_TABLE := {
	"dining_kitchen": {"raw_food": 6, "processed_food": 3, "food": 2, "filter": 1},
	"storage": {"parts": 4, "tool": 3, "filter": 2, "processed_food": 1},
	"maintenance": {"parts": 6, "tool": 4, "filter": 3},
	"archive": {"tool": 2, "filter": 1},
	"display": {"tool": 1},
	"interview_a": {"food": 1},
	"interview_b": {"food": 1},
	"lounge": {"food": 2, "processed_food": 1},
	"reading": {"tool": 1},
	"maker": {"parts": 3, "tool": 3},
	"movement": {"filter": 1},
	"common_court": {"food": 2, "processed_food": 2},
	"vestibule_a": {"food": 1},
	"vestibule_b": {"food": 1},
	"vestibule_c": {"food": 1},
	"vestibule_d": {"food": 1},
	"private": {"food": 1, "tool": 1},
}

var stacks: Array = []
var _next_id := 1
var blocked_rooms: Dictionary = {}
var rng := RandomNumberGenerator.new()

func setup(seed_value: int) -> void:
	rng.seed = seed_value ^ 0x5f3759df
	stacks.clear()
	_next_id = 1

## 按房间类型加权 + Seed 随机，在房间内投放资源点
func seed_from_manifest(manifest: Dictionary) -> void:
	var rooms: Array = manifest.get("rooms", [])
	for room in rooms:
		var rid := str(room.get("id", ""))
		var archetype := str(room.get("archetype", ""))
		var table: Dictionary = ROOM_DROP_TABLE.get(archetype, {})
		if table.is_empty():
			if str(room.get("privacy", "")) == "private":
				table = ROOM_DROP_TABLE.get("private", {})
			else:
				continue
		# 房间越大，堆数越多
		var area := float(room.get("area_m2", 20.0))
		var count := clampi(int(area / 14.0) + rng.randi_range(0, 1), 1, 6)
		var rect := Vector2(float(room.rect[2]), float(room.rect[3]))
		var origin := Vector2(float(room.rect[0]), float(room.rect[1]))
		for i in range(count):
			var kind := _weighted_pick(table)
			if kind == "":
				continue
			var stack := _new_stack(kind, origin, rect, int(room.get("floor", 1)), rid,
				float(room.get("area_m2", 20.0)))
			if not stack.is_empty():
				stacks.append(stack)

func _weighted_pick(table: Dictionary) -> String:
	var total := 0
	for key in table:
		total += int(table[key])
	if total <= 0:
		return ""
	var roll := rng.randi_range(1, total)
	var cursor := 0
	for key in table:
		cursor += int(table[key])
		if roll <= cursor:
			return str(key)
	return ""

func _new_stack(kind: String, room_origin: Vector2, room_size: Vector2, floor_index: int,
		room_id: String, area: float) -> Dictionary:
	# 堆内数量：小房间 1–3，大房间 2–8
	var amount := clampi(int(area / 18.0) + rng.randi_range(1, 3), 1, 12)
	# 位置：房间内随机点，离墙 0.6 m
	var margin := 0.6
	var px := room_origin.x + rng.randf_range(margin, maxf(margin, room_size.x - margin))
	var pz := room_origin.y + rng.randf_range(margin, maxf(margin, room_size.y - margin))
	var spoil := float(SPOIL_RATE.get(kind, 0.0))
	var stack := {
		"id": "stack_%03d" % _next_id,
		"kind": kind,
		"label": str(KIND_LABELS.get(kind, kind)),
		"amount": amount,
		"initial_amount": amount,
		"quality": snappedf(rng.randf_range(0.35, 1.0), 0.01),
		"freshness": snappedf(1.0 if spoil > 0.0 else 1.0, 0.01),
		"spoil_per_hour": spoil,
		"position": [snappedf(px, 0.01), snappedf(pz, 0.01)],
		"floor": floor_index,
		"room_id": room_id,
		"owner_id": "",
		"hidden": false,
		"registered": true,
		"carried_by": "",
		"state": "in_place",
	}
	_next_id += 1
	return stack

func stack_by_id(id: String) -> Dictionary:
	for s in stacks:
		if str(s.id) == id:
			return s
	return {}

func stacks_in_room(room_id: String) -> Array:
	var out: Array = []
	for s in stacks:
		if str(s.room_id) == room_id and str(s.get("state", "")) == "in_place":
			out.append(s)
	return out

## 逐堆计时变质：按经过的小时数衰减新鲜度与品质
func tick(hours: float, temperature_factor: float = 1.0) -> Array:
	var spoiled_now: Array = []
	for s in stacks:
		var rate := float(s.get("spoil_per_hour", 0.0)) * temperature_factor
		if rate <= 0.0:
			continue
		var before := float(s.freshness)
		var after := maxf(0.0, before - rate * hours)
		s.freshness = snappedf(after, 0.001)
		# 品质随新鲜度下降而下降
		if after < before:
			s.quality = snappedf(clampf(float(s.quality) * (0.5 + 0.5 * after / maxf(before, 0.001)), 0.0, 1.0), 0.01)
		if before > 0.0 and after <= 0.0:
			s.state = "spoiled"
			spoiled_now.append(str(s.id))
	return spoiled_now

func set_blocked_rooms(rooms: Dictionary) -> void:
	blocked_rooms = rooms.duplicate(true)

func add_units(kind: String, amount: int, room_id: String = "production") -> void:
	if amount <= 0:
		return
	var existing: Dictionary = {}
	for stack in stacks:
		if str(stack.get("kind", "")) == kind and str(stack.get("state", "")) == "in_place" \
				and bool(stack.get("registered", false)) and not bool(stack.get("hidden", false)) \
				and str(stack.get("room_id", "")) == room_id:
			existing = stack
			break
	if not existing.is_empty():
		existing["amount"] = int(existing.get("amount", 0)) + amount
		existing["initial_amount"] = int(existing.get("initial_amount", 0)) + amount
		return
	stacks.append({
		"id": "stack_%03d" % _next_id,
		"kind": kind,
		"label": str(KIND_LABELS.get(kind, kind)),
		"amount": amount,
		"initial_amount": amount,
		"quality": 1.0,
		"freshness": 1.0,
		"spoil_per_hour": float(SPOIL_RATE.get(kind, 0.0)),
		"position": [0.0, 0.0],
		"floor": 1,
		"room_id": room_id,
		"owner_id": "",
		"hidden": false,
		"registered": true,
		"carried_by": "",
		"state": "in_place",
	})
	_next_id += 1

## 实际库存（按类别汇总，只算未被藏匿且在库的）
func seed_starting_totals(manifest: Dictionary, totals: Dictionary) -> bool:
	stacks.clear()
	_next_id = 1
	var rooms: Array = manifest.get("rooms", [])
	var preferred := {
		"food": ["dining_kitchen", "common_court", "storage"],
		"processed_food": ["dining_kitchen", "storage", "lounge"],
		"raw_food": ["dining_kitchen", "storage"],
		"water": ["maintenance", "storage"],
		"water_untreated": ["maintenance", "storage"],
		"filter": ["maintenance", "storage"],
		"parts": ["maintenance", "storage"],
		"tool": ["maintenance", "storage", "maker"],
	}
	for kind in totals:
		var amount := int(totals[kind])
		if amount <= 0:
			continue
		var room: Dictionary = {}
		for wanted in preferred.get(str(kind), ["storage"]):
			for candidate in rooms:
				if str(candidate.get("archetype", "")) == str(wanted):
					room = candidate
					break
			if not room.is_empty():
				break
		if room.is_empty():
			for candidate in rooms:
				if str(candidate.get("privacy", "")) == "public":
					room = candidate
					break
		if room.is_empty():
			return false
		var rect: Array = room.get("rect", [])
		if rect.size() != 4:
			return false
		var stack := _new_stack(str(kind), Vector2(float(rect[0]), float(rect[1])),
			Vector2(float(rect[2]), float(rect[3])), int(room.get("floor", 1)),
			str(room.get("id", "")), float(room.get("area_m2", 20.0)))
		stack["amount"] = amount
		stack["initial_amount"] = amount
		stack["registered"] = true
		stacks.append(stack)
	return true

func actual_totals() -> Dictionary:
	var totals := {}
	for s in stacks:
		if str(s.get("state", "")) != "in_place":
			continue
		if bool(s.get("hidden", false)):
			continue
		var kind := str(s.kind)
		totals[kind] = int(totals.get(kind, 0)) + int(s.amount)
	return totals

## 登记库存：只算 registered 的（可与实际量不一致）
func registered_totals() -> Dictionary:
	var totals := {}
	for s in stacks:
		if str(s.get("state", "")) != "in_place":
			continue
		if not bool(s.get("registered", false)):
			continue
		var kind := str(s.kind)
		totals[kind] = int(totals.get(kind, 0)) + int(s.amount)
	return totals

## 登记差异（登记 - 实际）。正数=账实不符（少了东西），负数=多登记
func discrepancy() -> Dictionary:
	var actual := actual_totals()
	var reg := registered_totals()
	var keys := {}
	for k in actual:
		keys[k] = true
	for k in reg:
		keys[k] = true
	var out := {}
	for k in keys:
		var delta := int(reg.get(k, 0)) - int(actual.get(k, 0))
		if delta != 0:
			out[k] = delta
	return out

## 玩家安排采集任务：选人 + 选房间 + 选物品
func plan_collection(resident_id: String, room_id: String, kind: String, capacity_kg: float) -> Dictionary:
	if blocked_rooms.has(room_id):
		return {"ok": false, "reason": "room_locked", "room_id": room_id, "resident_id": resident_id}
	var candidates: Array = []
	for s in stacks:
		if str(s.room_id) != room_id:
			continue
		if str(s.get("state", "")) != "in_place":
			continue
		if bool(s.get("hidden", false)):
			continue
		if kind != "" and str(s.kind) != kind:
			continue
		candidates.append(s)
	if candidates.is_empty():
		return {"ok": false, "reason": "no_matching_stack", "room_id": room_id, "kind": kind}
	candidates.sort_custom(func(a, b): return float(a.freshness) < float(b.freshness))
	var picked: Array = []
	var carried := 0.0
	for s in candidates:
		var mass_per := float(ITEM_MASS.get(str(s.kind), 1.0))
		var can_take := int(floor((capacity_kg - carried) / mass_per))
		if can_take <= 0:
			break
		var take := mini(can_take, int(s.amount))
		if take <= 0:
			continue
		picked.append({"stack_id": str(s.id), "kind": str(s.kind), "take": take})
		carried += float(take) * mass_per
	if picked.is_empty():
		return {"ok": false, "reason": "capacity_too_small", "room_id": room_id}
	return {
		"ok": true,
		"resident_id": resident_id,
		"room_id": room_id,
		"picked": picked,
		"carried_kg": snappedf(carried, 0.01),
		"capacity_kg": capacity_kg,
	}

## 执行采集：扣堆、算耗时、判定路途事件
func execute_collection(plan: Dictionary, hours: float, risk: float = 0.0) -> Dictionary:
	if not bool(plan.get("ok", false)):
		return plan
	var room_id := str(plan.get("room_id", ""))
	if blocked_rooms.has(room_id):
		return {"ok": false, "reason": "room_locked", "room_id": room_id}
	var harvested: Array = []
	for pick in plan.picked:
		var s := stack_by_id(str(pick.stack_id))
		if s.is_empty():
			continue
		if str(s.get("room_id", "")) != room_id or str(s.get("state", "")) != "in_place" \
				or bool(s.get("hidden", false)) or str(s.get("kind", "")) != str(pick.get("kind", "")):
			continue
		var take := mini(maxi(0, int(pick.get("take", 0))), maxi(0, int(s.get("amount", 0))))
		if take <= 0:
			continue
		s.amount = int(s.amount) - take
		if int(s.amount) <= 0:
			s.state = "consumed"
		harvested.append({"stack_id": str(s.id), "kind": str(s.kind), "amount": take,
			"quality": float(s.quality), "freshness": float(s.freshness)})
	if harvested.is_empty():
		return {"ok": false, "reason": "no_available_stacks", "room_id": room_id}
	# 路途事件：风险驱动
	var incident := ""
	if risk > 0.0 and rng.randf() < clampf(risk, 0.0, 0.95):
		incident = _roll_incident()
	var lost := 0
	if not incident.is_empty():
		# 减损 / 丢失
		var lose_ratio := rng.randf_range(0.15, 0.55)
		for h in harvested:
			var lose := int(round(float(h.amount) * lose_ratio))
			h.lost = lose
			lost += lose
	return {
		"ok": true,
		"resident_id": str(plan.get("resident_id", "")),
		"harvested": harvested,
		"incident": incident,
		"lost_units": lost,
		"hours": hours,
		"carried_kg": float(plan.get("carried_kg", 0.0)),
	}

func _roll_incident() -> String:
	var roll := rng.randi_range(0, 99)
	if roll < 35:
		return "contested"      # 被他人占用/争抢
	elif roll < 62:
		return "spill"          # 洒落/破损
	elif roll < 82:
		return "delay"          # 延误，耗时增加
	return "spoiled_on_route"   # 途中变质

## 入库：把采集结果放回某个房间
func store_harvest(result: Dictionary, room_id: String, floor_index: int) -> void:
	for h in result.get("harvested", []):
		var lost := int(h.get("lost", 0))
		var net := int(h.amount) - lost
		if net <= 0:
			continue
		stacks.append({
			"id": "stack_%03d" % _next_id,
			"kind": str(h.kind),
			"label": str(KIND_LABELS.get(str(h.kind), str(h.kind))),
			"amount": net,
			"initial_amount": net,
			"quality": float(h.get("quality", 0.8)),
			"freshness": snappedf(float(h.get("freshness", 1.0)), 0.01),
			"spoil_per_hour": float(SPOIL_RATE.get(str(h.kind), 0.0)),
			"position": [0.0, 0.0],
			"floor": floor_index,
			"room_id": room_id,
			"owner_id": "",
			"hidden": false,
			"registered": false,   # 刚入库还没登记
			"carried_by": "",
			"state": "in_place",
		})
		_next_id += 1

## 后勤交接：仅在实际送抵后生成独立的待登记堆，不合并到旧账。
func receive_field_supply(point_id: String, kind: String, amount: int, room_id: String, floor_index: int, position: Vector2) -> Dictionary:
	if point_id.is_empty() or blocked_rooms.has(room_id) or not ITEM_MASS.has(kind) or amount <= 0:
		return {}
	for s in stacks:
		if str(s.get("field_point_id", "")) == point_id:
			return {}
	var stack := {"id":"stack_%03d" % _next_id, "kind":kind, "label":str(KIND_LABELS.get(kind, kind)),
		"amount":amount, "initial_amount":amount, "quality":1.0, "freshness":1.0,
		"spoil_per_hour":float(SPOIL_RATE.get(kind, 0.0)), "position":[position.x, position.y],
		"floor":floor_index, "room_id":room_id, "owner_id":"", "hidden":false, "registered":false,
		"carried_by":"", "state":"in_place", "field_point_id":point_id}
	stacks.append(stack)
	_next_id += 1
	return stack

## 登记：把某个房间的未登记堆标记为已登记
func register_room(room_id: String, clerk_id: String, known_deliveries_only: bool = false) -> Dictionary:
	if blocked_rooms.has(room_id):
		return {"registered_stacks":0, "registered_units":0, "clerk_id":clerk_id}
	var registered := 0
	var units := 0
	for s in stacks:
		if str(s.room_id) != room_id:
			continue
		if str(s.get("state", "")) != "in_place":
			continue
		if bool(s.get("registered", false)) or bool(s.get("hidden", false)):
			continue
		if known_deliveries_only and not s.has("field_point_id"):
			continue
		s.registered = true
		s["registered_by"] = clerk_id
		registered += 1
		units += int(s.amount)
	return {"registered_stacks": registered, "registered_units": units, "clerk_id": clerk_id}

## 藏匿：把某堆设为隐藏（实际存在但不计入可见库存）
func hide_stack(stack_id: String, owner_id: String) -> bool:
	var s := stack_by_id(stack_id)
	if s.is_empty():
		return false
	s.hidden = true
	s.owner_id = owner_id
	return true

## 消耗：按优先级取用
func consume(kind: String, amount: int) -> Dictionary:
	var remaining := maxi(0, amount)
	var taken := 0
	var from: Array = []
	# 只从可接近的实物取用；是否登记不决定是否物理可用。
	var pool: Array = []
	for s in stacks:
		if str(s.kind) != kind:
			continue
		if str(s.get("state", "")) != "in_place" or bool(s.get("hidden", false)) \
				or blocked_rooms.has(str(s.get("room_id", ""))):
			continue
		pool.append(s)
	pool.sort_custom(func(a, b): return float(a.freshness) < float(b.freshness))
	for s in pool:
		if remaining <= 0:
			break
		var take := mini(remaining, maxi(0, int(s.amount)))
		if take <= 0:
			continue
		s.amount = int(s.amount) - take
		remaining -= take
		taken += take
		from.append(str(s.id))
		if int(s.amount) <= 0:
			s.state = "consumed"
	return {"requested": amount, "taken": taken, "shortfall": remaining, "from": from}

## 原子加工基础接口：全部投入有效且可达时才扣减并生成产出。
## 当前不调度工人，也不代表旧工单已经接入；调用者负责时间、品质和权限。
func convert_units(inputs: Dictionary, outputs: Dictionary, output_room: String) -> Dictionary:
	if inputs.is_empty() or outputs.is_empty() or output_room.is_empty():
		return {"ok": false, "reason": "invalid_recipe"}
	if blocked_rooms.has(output_room):
		return {"ok": false, "reason": "output_room_locked"}
	for group in [inputs, outputs]:
		for kind in group:
			var amount = group[kind]
			if str(kind).is_empty() or not (amount is int or amount is float):
				return {"ok": false, "reason": "invalid_quantity", "kind": str(kind)}
			if float(amount) <= 0.0 or float(amount) != floor(float(amount)):
				return {"ok": false, "reason": "invalid_quantity", "kind": str(kind)}
	# 预检与 consume 使用同一可达性条件，隐藏堆、锁门堆及已耗尽堆不能充当原料。
	for kind in inputs:
		var available := 0
		for s in stacks:
			if str(s.get("kind", "")) != str(kind) or str(s.get("state", "")) != "in_place":
				continue
			if bool(s.get("hidden", false)) or blocked_rooms.has(str(s.get("room_id", ""))):
				continue
			available += maxi(0, int(s.get("amount", 0)))
		if available < int(inputs[kind]):
			return {"ok": false, "reason": "insufficient_input", "kind": str(kind), "needed": int(inputs[kind]), "available": available}
	var consumed: Dictionary = {}
	for kind in inputs:
		consumed[str(kind)] = consume(str(kind), int(inputs[kind]))
	for kind in outputs:
		add_units(str(kind), int(outputs[kind]), output_room)
	return {"ok": true, "inputs": inputs.duplicate(true), "outputs": outputs.duplicate(true),
		"consumed": consumed, "output_room": output_room}

## 可追溯的短缺纪录
func shortage_record(records: Array, kind: String, needed: int, got: int) -> Dictionary:
	return {
		"kind": kind,
		"needed": needed,
		"got": got,
		"shortfall": maxi(0, needed - got),
		"cause_chain": records.duplicate(true),
	}