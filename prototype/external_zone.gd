extends RefCounted
## 外部 PCG 区域生成器。
##
## 设计依据（用户确认）：
##  - 外部是若干个可进出的独立场景
##  - 出去一次是一段时间，不是一次点击
##  - 可采集、可交涉、可带回东西与消息
##
## 生成三类地块：废墟 / 集散点 / 管线区。每类有不同的资源与风险。

const ZONE_TYPES := [
	{
		"id": "ruins",
		"label": "废墟",
		"desc": "塌了一半的旧楼",
		"resource_bias": {"parts": 0.45, "tool": 0.25, "raw_food": 0.15, "filter": 0.15},
		"risk": 0.35,
		"hours": 3.0,
		"encounter_chance": 0.25,
	},
	{
		"id": "depot",
		"label": "集散点",
		"desc": "别人也在来的地方",
		"resource_bias": {"raw_food": 0.35, "processed_food": 0.30, "filter": 0.20, "parts": 0.15},
		"risk": 0.45,
		"hours": 2.5,
		"encounter_chance": 0.45,
	},
	{
		"id": "pipes",
		"label": "管线区",
		"desc": "还有水在流",
		"resource_bias": {"filter": 0.50, "parts": 0.30, "tool": 0.20},
		"risk": 0.30,
		"hours": 3.5,
		"encounter_chance": 0.15,
	},
]

## 生成一个外部区域
## seed_value: 世界种子；zone_index: 第几个区域
static func generate(seed_value: int, zone_index: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + zone_index * 104729
	var ztype: Dictionary = ZONE_TYPES[rng.randi_range(0, ZONE_TYPES.size() - 1)]
	var grid_w := 18 + rng.randi_range(0, 8)
	var grid_h := 12 + rng.randi_range(0, 6)
	var cells: Array = []
	# 程序化地块：0=空地 1=墙 2=可采集 3=障碍
	for y in range(grid_h):
		var row: Array = []
		for x in range(grid_w):
			var v := 0
			var edge := (x == 0 or y == 0 or x == grid_w - 1 or y == grid_h - 1)
			if edge:
				v = 1
			else:
				var r := rng.randf()
				if r < 0.12:
					v = 1
				elif r < 0.22:
					v = 2
				elif r < 0.27:
					v = 3
			row.append(v)
		cells.append(row)
	# 资源点：从可采集格子里抽
	var nodes: Array = []
	var kinds: Array = ztype.resource_bias.keys()
	var weights: Array = ztype.resource_bias.values()
	for y in range(1, grid_h - 1):
		for x in range(1, grid_w - 1):
			if int(cells[y][x]) != 2:
				continue
			var kind := _weighted_pick(rng, kinds, weights)
			nodes.append({
				"id": "node_%d_%d" % [x, y],
				"grid": [x, y],
				"kind": kind,
				"amount": rng.randi_range(1, 5),
				"freshness": snappedf(rng.randf_range(0.4, 1.0), 0.01) if kind in ["raw_food", "processed_food"] else 1.0,
			})
	return {
		"id": "zone_%02d" % zone_index,
		"type": str(ztype.id),
		"label": str(ztype.label),
		"desc": str(ztype.desc),
		"grid_w": grid_w,
		"grid_h": grid_h,
		"cells": cells,
		"nodes": nodes,
		"risk": float(ztype.risk),
		"hours": float(ztype.hours),
		"encounter_chance": float(ztype.encounter_chance),
	}

static func _weighted_pick(rng: RandomNumberGenerator, keys: Array, weights: Array) -> String:
	var total := 0.0
	for w in weights:
		total += float(w)
	var roll := rng.randf() * total
	var cur := 0.0
	for i in range(keys.size()):
		cur += float(weights[i])
		if roll <= cur:
			return str(keys[i])
	return str(keys[keys.size() - 1])

## 生成一批区域
static func generate_set(seed_value: int, count: int = 3) -> Array:
	var out: Array = []
	for i in range(count):
		out.append(generate(seed_value, i))
	return out

## 一次外出：采集 + 遭遇
## zone: 区域字典；carry_kg: 携带上限；risk_bonus: 额外风险
static func expedition(zone: Dictionary, carry_kg: float, risk_bonus: float = 0.0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(str(zone.get("id", "")).hash()) + int(carry_kg * 100)
	var picked: Array = []
	var carried := 0.0
	var mass := {"raw_food": 1.2, "processed_food": 0.5, "parts": 2.0, "filter": 0.8, "tool": 1.5}
	var nodes: Array = zone.get("nodes", []).duplicate()
	# 随机顺序拿
	for i in range(nodes.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = nodes[i]
		nodes[i] = nodes[j]
		nodes[j] = tmp
	for n in nodes:
		var m := float(mass.get(str(n.kind), 1.0))
		var can := int(floor((carry_kg - carried) / m))
		if can <= 0:
			break
		var take := mini(can, int(n.amount))
		if take <= 0:
			continue
		picked.append({"kind": str(n.kind), "amount": take, "node": str(n.id)})
		carried += float(take) * m
	# 遭遇
	var enc := ""
	var encounter_chance := float(zone.get("encounter_chance", 0.2)) + risk_bonus
	if rng.randf() < clampf(encounter_chance, 0.0, 0.95):
		var roll := rng.randi_range(0, 99)
		if roll < 40:
			enc = "someone_else"
		elif roll < 70:
			enc = "blocked_path"
		else:
			enc = "injury"
	# 损失
	var lost := 0
	if enc == "injury" or enc == "blocked_path":
		var ratio := rng.randf_range(0.1, 0.4)
		for p in picked:
			var l := int(round(float(p.amount) * ratio))
			p["lost"] = l
			lost += l
	return {
		"ok": true,
		"zone": str(zone.get("id", "")),
		"picked": picked,
		"carried_kg": snappedf(carried, 0.01),
		"encounter": enc,
		"lost": lost,
		"hours": float(zone.get("hours", 3.0)),
	}

## 遭遇文案（图形化短标签）
static func encounter_label(enc: String) -> String:
	var labels := {
		"someone_else": "别人也在这儿",
		"blocked_path": "路被堵了",
		"injury": "有人受伤",
	}
	return str(labels.get(enc, ""))