extends RefCounted
## 世界系统总成（World Systems Hub）
##
## 存在的理由：涌现引擎 / 社交记忆 / 经济-生存-经营 / 共病 / 动态响应 这 5 个模块
## 此前只有探针在调用，生产代码引用为 0。本文件是它们唯一的接线点，
## 由 sim.execute() 每段调用一次，结果写进 state.systems 供界面读取。
##
## 职责边界（避免双重结算）：
##   - 库存与消耗仍然由 sim + survival_layer 结算，本文件**不扣库存**；
##   - 本文件只做「读实际数值 → 算压力/张力/记忆/评级」，不改人物存亡。

const EM = preload("res://emergence_engine.gd")
const SM = preload("res://social_memory.gd")
const ESM = preload("res://economy_survival_management.gd")
const DR = preload("res://dynamic_response.gd")
const CB = preload("res://comorbidity.gd")

## 6 个功能分区 → 房间 id。与 sim.TASKS 的 zone 索引一一对应。
const ZONE_ROOMS := ["private_01", "dining_kitchen", "maintenance", "archive", "vestibule_a", "common_court"]
const ZONE_LABELS := ["居住/休息", "餐厅/配给", "资源/维护", "评估/档案", "隔离/复核", "议事/通讯"]

## 房间几何：同层相邻的矩形会互相接触，proximity() 才能算出 0.4 的「可听见」。
## 数值取自 PCG 契约的 0.5 m 栅格习惯（整米、不重叠）。
const ROOM_INFO := {
	"dining_kitchen": {"floor": 1, "rect": [-24.0, -6.0, 10.0, 12.0]},
	"maintenance": {"floor": 1, "rect": [-12.0, -6.0, 10.0, 12.0]},
	"common_court": {"floor": 1, "rect": [0.0, -6.0, 10.0, 12.0]},
	"archive": {"floor": 1, "rect": [12.0, -6.0, 10.0, 12.0]},
	"private_01": {"floor": 2, "rect": [-24.0, 8.0, 10.0, 12.0]},
	"vestibule_a": {"floor": 2, "rect": [-12.0, 8.0, 10.0, 12.0]},
}

const MAX_PENDING := 4
const CONCURRENT := 3

func room_map() -> Dictionary:
	return ROOM_INFO

func adjacency() -> Dictionary:
	# 同层相邻（矩形相接）。手工列出，避免每次 tick 重算。
	return {
		"dining_kitchen": ["maintenance"],
		"maintenance": ["dining_kitchen", "common_court"],
		"common_court": ["maintenance", "archive"],
		"archive": ["common_court"],
		"private_01": ["vestibule_a"],
		"vestibule_a": ["private_01"],
	}

## 房间 id → 显示名
static func room_label(rid: String) -> String:
	var idx := ZONE_ROOMS.find(rid)
	if idx >= 0:
		return str(ZONE_LABELS[idx])
	return rid

## 从居民状态推出他此刻在哪个房间（用 last_zone，拿不到就用休息区）
static func room_of(person: Dictionary) -> String:
	var z := int(person.get("last_zone", 0))
	if z < 0 or z >= ZONE_ROOMS.size():
		return str(ZONE_ROOMS[0])
	return str(ZONE_ROOMS[z])

## ─────────────────────────── 初始化 ───────────────────────────

static func init_state() -> Dictionary:
	return {
		"tick": 0,
		"emergence": {"events": [], "handled": [], "history": []},
		"social": {
			"memories": {},
			"models": {},
			"sayings": [],
			"rumors": [],
			"public_opinion": [],
		},
		"economy": {"last": {}, "runway": {}, "history": []},
		"comorbidity": {},
		"last_summary": {},
	}

## ─────────────────────────── 主 tick ───────────────────────────

## 每段调用一次。返回可直接展示的摘要。
func tick(state: Dictionary, board: Dictionary, actions: Dictionary, outputs: Dictionary, report_turn: int) -> Dictionary:
	if not state.has("systems") or not (state.get("systems") is Dictionary):
		state["systems"] = init_state()
	var sys: Dictionary = state["systems"]
	sys["tick"] = int(sys.get("tick", 0)) + 1
	var tick_no := int(sys["tick"])

	var roster: Array = state.get("residents", [])
	var room_of: Dictionary = {}
	for p in roster:
		room_of[str(p.get("id", ""))] = room_of_room(p)

	# ① 涌现：张力扫描 → 并发事件 → 旧事件恶化
	var emergence := _run_emergence(state, sys, roster, report_turn)

	# ② 社交记忆：行为 → 目击 → 记忆 → 说法 → 谣传 → 舆情
	var social := _run_social(sys, roster, room_of, tick_no)

	# ③ 经济-生存-经营：readiness / 需求 / 防御加成 / KPI
	var economy := _run_economy(state, sys, roster, outputs, board, report_turn)

	# 把生存压力反向加到防御强度上（这是原有设计里缺的一环）
	_apply_pressure_to_defense(state, roster, economy)

	var summary := {
		"tick": tick_no,
		"pending_events": (emergence.get("events", []) as Array).size(),
		"severity_max": float(emergence.get("severity_max", 0.0)),
		"sayings": (social.get("sayings", []) as Array).size(),
		"rumors": (social.get("rumors", []) as Array).size(),
		"opinion": (social.get("public_opinion", []) as Array).size(),
		"kpi_score": float(economy.get("score", 0.0)),
		"kpi_grade": str(economy.get("grade", "")),
		"runway_food": int((economy.get("runway", {}) as Dictionary).get("food", 0)),
		"runway_water": int((economy.get("runway", {}) as Dictionary).get("water", 0)),
	}
	sys["last_summary"] = summary
	return summary

## room_of(room) 与静态函数同名冲突，单独拆出来。
static func room_of_room(person: Dictionary) -> String:
	return room_of(person)

## ─────────────────────────── ① 涌现 ───────────────────────────

func _run_emergence(state: Dictionary, sys: Dictionary, roster: Array, report_turn: int) -> Dictionary:
	var em: Dictionary = sys.get("emergence", {})
	var events: Array = em.get("events", [])

	# 旧事件先老化：没人处理就变严重，5 tick 后自动按最坏方式收场
	var aged: Array = []
	for e in events:
		var copy: Dictionary = (e as Dictionary).duplicate(true)
		if str(copy.get("state", "pending")) == "pending":
			copy["age"] = int(copy.get("age", 0)) + 1
			copy["severity"] = snappedf(minf(1.0, float(copy.get("severity", 0.0)) + 0.03), 0.01)
			if int(copy["age"]) >= 5:
				copy["state"] = "auto_resolved"
				copy["resolution"] = "没人处理，代价落在了具体的人身上"
				state["unserved"] = int(state.get("unserved", 0)) + 1
				for pid in [str(copy.get("a", "")), str(copy.get("b", ""))]:
					if pid == "":
						continue
					for p in state.get("residents", []):
						if str(p.get("id", "")) == pid:
							p["trust"] = maxi(0, int(p.get("trust", 50)) - 3)
							p["anger"] = mini(100, int(p.get("anger", 20)) + 4)
		aged.append(copy)

	# 只保留未处理的
	var pending: Array = []
	for e in aged:
		if str(e.get("state", "pending")) == "pending":
			pending.append(e)

	# 新事件：三因子张力 → 并发事件
	# 注意：emergence_engine.proximity() 读的是 current_room / room_id，
	# 而 resident 只存 last_zone。必须先把房间写进副本，否则 proxim 恒为 0、
	# 张力恒为 0、永远不产生事件（这是接线时最容易漏的一处）。
	var decorated: Array = []
	for p in roster:
		var c: Dictionary = (p as Dictionary).duplicate(true)
		c["current_room"] = room_of_room(p)
		decorated.append(c)
	var context := {
		"stock": state.get("stock", {}),
		"population": maxi(1, (state.get("residents", []) as Array).size()),
		"room_map": room_map(),
		"relations": state.get("relationships", {}),
	}
	var fresh: Array = EM.generate_concurrent(decorated, context, CONCURRENT)
	for e in fresh:
		if str(e.get("template", "")) == "idle":
			continue
		# 同两人同模板不重复堆叠
		var dup := false
		for old in pending:
			if str(old.get("template", "")) == str(e.get("template", "")) \
					and str(old.get("a", "")) == str(e.get("a", "")) \
					and str(old.get("b", "")) == str(e.get("b", "")):
				dup = true
				break
		if not dup:
			e["created_tick"] = int(sys.get("tick", 0))
			e["report_turn"] = report_turn
			pending.append(e)

	# 上限：按严重度保留最严重的几条，其余标记溢出
	pending.sort_custom(func(x, y): return float(x.get("severity", 0.0)) > float(y.get("severity", 0.0)))
	if pending.size() > MAX_PENDING:
		for i in range(MAX_PENDING, pending.size()):
			var over: Dictionary = pending[i]
			over["state"] = "shelved"
			over["resolution"] = "这段顾不上，先记着"
		pending = pending.slice(0, MAX_PENDING)

	var sev_max := 0.0
	for e in pending:
		sev_max = maxf(sev_max, float(e.get("severity", 0.0)))

	em["events"] = pending
	em["severity_max"] = snappedf(sev_max, 0.01)
	sys["emergence"] = em
	return em

## ─────────────────────────── ② 社交记忆 ───────────────────────────

func _run_social(sys: Dictionary, roster: Array, room_of: Dictionary, tick_no: int) -> Dictionary:
	var s: Dictionary = sys.get("social", {})
	var memories: Dictionary = s.get("memories", {})
	var models: Dictionary = s.get("models", {})

	var result: Dictionary = SM.social_tick_full(roster, room_of, adjacency(), memories, models, tick_no)
	s["memories"] = result.get("memories", memories)
	s["models"] = result.get("models", models)

	# 新说法并入，最多留 12 条，避免无限增长
	var sayings: Array = s.get("sayings", [])
	for line in result.get("sayings", []):
		sayings.append(line)
	if sayings.size() > 12:
		sayings = sayings.slice(sayings.size() - 12, sayings.size())
	s["sayings"] = sayings

	# 同一件事被 2 人以上复述 → 谣传
	var rumors: Array = s.get("rumors", [])
	var merged: Array = SM.merge_sayings(sayings)
	for r in merged:
		var dup := false
		for old in rumors:
			if str(old.get("text", "")) == str(r.get("text", "")):
				dup = true
				break
		if not dup:
			rumors.append(r)
	if rumors.size() > 8:
		rumors = rumors.slice(rumors.size() - 8, rumors.size())
	s["rumors"] = rumors

	# 被 3 人以上重复 → 舆情
	s["public_opinion"] = SM.to_public_opinion(rumors, 3)
	sys["social"] = s
	return s

## ─────────────────────────── ③ 经济-生存-经营 ───────────────────────────

func _run_economy(state: Dictionary, sys: Dictionary, roster: Array, outputs: Dictionary,
		board: Dictionary, report_turn: int) -> Dictionary:
	var stock: Dictionary = state.get("stock", {})
	var population := maxi(1, roster.size())

	# 只读实算：不改库存
	var runway: Dictionary = ESM.runway(stock, population)

	# 需求满足：用真实库存 + 真实协作质量
	var coop: float = _cooperation_quality(roster, state)
	var need_input := {
		"rest_hours": _rest_ratio(roster),
		"shelter": 1.0,
		"predictability": clampf(1.0 - float(state.get("pollution", 0)) / 100.0, 0.0, 1.0),
		"contact": coop,
		"recognition": clampf(float(state.get("mutual_aid", 0)) / maxf(1.0, float(population)), 0.0, 1.0),
	}
	var need: Dictionary = ESM.need_satisfaction({}, stock, need_input)
	var boost: float = ESM.stress_to_defense_boost(need)

	# 产出比：本段真实完成人数 / 在册人数 × 技能
	var worked := int(outputs.get("worked", 0))
	var avg_skill := _avg_skill(roster)
	var output_ratio := clampf(float(worked) / float(population) * 0.6 + avg_skill / 100.0 * 0.4, 0.0, 1.2)

	var survival_rate := clampf(
		float(stock.get("food", 0)) / float(population) * 0.5
		+ float(stock.get("water", 0)) / float(population) * 0.5, 0.0, 1.0)
	var stock_health := 0.0
	for k in ["food", "water", "parts"]:
		stock_health += clampf(float(stock.get(k, 0)) / float(population) / 3.0, 0.0, 1.0)
	stock_health = stock_health / 3.0

	var eval_result: Dictionary = ESM.evaluate_segment({
		"survival_rate": survival_rate,
		"stock_health": stock_health,
		"output": output_ratio,
		"cooperation": coop,
		"traceability": clampf(float(state.get("evidence", 0)) / 100.0, 0.0, 1.0),
	})

	var loop: Array = []
	loop.append("库存可撑 %d 段（饭）/ %d 段（水）" % [int(runway.get("food", 0)), int(runway.get("water", 0))])
	loop.append("需求满足 %d%%，防御强度 +%.2f" % [int(float(need.get("overall", 0.0)) * 100.0), boost])
	loop.append("协作 %.2f → 产出 %.2f" % [coop, output_ratio])
	loop.append("评级 %s（%d 分）" % [str(eval_result.get("grade", "")), int(eval_result.get("score", 0))])

	var ec: Dictionary = sys.get("economy", {})
	ec["last"] = {
		"runway": runway,
		"need": need,
		"defense_boost": snappedf(boost, 0.01),
		"cooperation": snappedf(coop, 0.01),
		"output_ratio": snappedf(output_ratio, 0.01),
		"score": float(eval_result.get("score", 0.0)),
		"grade": str(eval_result.get("grade", "")),
		"kpis": eval_result.get("kpis", {}),
		"loop": loop,
		"report_turn": report_turn,
	}
	ec["runway"] = runway
	var hist: Array = ec.get("history", [])
	hist.append({"turn": report_turn, "score": float(eval_result.get("score", 0.0)),
		"grade": str(eval_result.get("grade", ""))})
	if hist.size() > 12:
		hist = hist.slice(hist.size() - 12, hist.size())
	ec["history"] = hist
	sys["economy"] = ec

	return {
		"score": float(eval_result.get("score", 0.0)),
		"grade": str(eval_result.get("grade", "")),
		"runway": runway,
		"need": need,
		"boost": boost,
	}

func _cooperation_quality(roster: Array, state: Dictionary) -> float:
	# 协作质量 = 关系均值归一 × (1 - 防御阻碍)
	var rel: Dictionary = state.get("relationships", {})
	var sum := 0.0
	var n := 0
	for a in rel:
		for b in rel[a]:
			sum += float(rel[a][b])
			n += 1
	var base := (sum / maxf(1.0, float(n))) / 100.0
	var blocked := 0.0
	for p in roster:
		blocked += _defense_intensity(p)
	blocked = clampf(blocked / maxf(1.0, float(roster.size())), 0.0, 1.0)
	return clampf(base * (1.0 - blocked * 0.45), 0.05, 1.0)

static func _defense_intensity(person: Dictionary) -> float:
	var st: Dictionary = person.get("defense_state", {})
	var active: Dictionary = st.get("active", {})
	var total := 0.0
	for did in active:
		total += float((active[did] as Dictionary).get("intensity", 0.0))
	return clampf(total, 0.0, 1.5)

func _rest_ratio(roster: Array) -> float:
	if roster.is_empty():
		return 0.0
	var rested := 0
	for p in roster:
		if int(p.get("fatigue", 50)) < 45:
			rested += 1
	return float(rested) / float(roster.size())

func _avg_skill(roster: Array) -> float:
	if roster.is_empty():
		return 0.0
	var sum := 0.0
	for p in roster:
		# 注意：resident 的 skills 是「技能 id 数组」，不是字典。早期代码两种都写过，
		# 这里两种都接受，避免再因为类型假设崩掉。
		var raw = p.get("skills", [])
		var n := 0
		if raw is Dictionary:
			n = (raw as Dictionary).size()
		elif raw is Array:
			n = (raw as Array).size()
		sum += 40.0 + float(n) * 8.0
	return clampf(sum / float(roster.size()), 0.0, 100.0)

## 生存压力 → 防御强度。原先没有任何代码做这一步，防御与资源是两套互不相干的数。
func _apply_pressure_to_defense(state: Dictionary, roster: Array, economy: Dictionary) -> void:
	var boost: float = float(economy.get("boost", 0.0))
	if boost <= 0.0:
		return
	for p in roster:
		var ds: Dictionary = p.get("defense_state", {})
		var active: Dictionary = ds.get("active", {})
		if active.is_empty():
			continue
		for did in active:
			var entry: Dictionary = active[did]
			entry["intensity"] = clampf(float(entry.get("intensity", 0.4)) + boost * 0.25, 0.0, 1.0)
		ds["active"] = active
		p["defense_state"] = ds

## ─────────────────────────── ④ 应对：动态响应 ───────────────────────────

## 列出某个涌现事件的可选应对（规则层给候选，模型层只改措辞）
func responses_for(state: Dictionary, event_id: String) -> Array:
	var event := find_event(state, event_id)
	if event.is_empty():
		return []
	var a := _find_resident(state, str(event.get("a", "")))
	var b := _find_resident(state, str(event.get("b", "")))
	if a.is_empty() or b.is_empty():
		return []
	return DR.candidate_responses(event, a, b)

## 选定一个应对，写回事件与关系
func apply_response(state: Dictionary, event_id: String, response_id: String) -> Dictionary:
	var event := find_event(state, event_id)
	if event.is_empty():
		return {"ok": false, "error": "事件不存在"}
	var a := _find_resident(state, str(event.get("a", "")))
	var b := _find_resident(state, str(event.get("b", "")))
	if a.is_empty() or b.is_empty():
		return {"ok": false, "error": "事件当事人缺失"}
	var candidates: Array = DR.candidate_responses(event, a, b)
	var chosen: Dictionary = {}
	for c in candidates:
		if str(c.get("id", "")) == response_id:
			chosen = c
			break
	if chosen.is_empty():
		return {"ok": false, "error": "无效应对"}
	var rel_key_a := str(a.get("id", ""))
	var rel_key_b := str(b.get("id", ""))
	var relations: Dictionary = state.get("relationships", {})
	var applied: Dictionary = DR.apply_response(event, chosen, a, b, relations)
	var out_relation: Dictionary = applied.get("relations", relations)
	state["relationships"] = out_relation
	var note := str(applied.get("note", chosen.get("label", "")))
	var delayed := str((applied.get("event", {}) as Dictionary).get("state", "")) == "deferred"
	if delayed:
		var sys: Dictionary = state.get("systems", {})
		var emergence: Dictionary = sys.get("emergence", {})
		var events: Array = emergence.get("events", [])
		for i in range(events.size()):
			if str((events[i] as Dictionary).get("id", "")) == event_id:
				events[i] = applied.get("event", event).duplicate(true)
				break
		emergence["events"] = events
		sys["emergence"] = emergence
		state["systems"] = sys
		return {"ok": true, "applied": applied, "deferred": true}
	_resolve_event(state, event_id, note, "player", applied.get("event", {}))
	return {"ok": true, "applied": applied, "deferred": false}

## 自由输入：玩家自己写一句话，解析成一种应对
func apply_free_text(state: Dictionary, event_id: String, text: String) -> Dictionary:
	var event := find_event(state, event_id)
	if event.is_empty():
		return {"ok": false, "error": "事件不存在"}
	var a := _find_resident(state, str(event.get("a", "")))
	var b := _find_resident(state, str(event.get("b", "")))
	if a.is_empty() or b.is_empty():
		return {"ok": false, "error": "事件当事人缺失"}
	var parsed: Dictionary = DR.free_input_to_response(text, event, a, b)
	if not bool(parsed.get("ok", false)):
		return parsed
	var resp: Dictionary = parsed.get("response", {})
	return apply_response(state, event_id, str(resp.get("id", "")))

func _resolve_event(state: Dictionary, event_id: String, resolution: String, by: String, applied_event: Dictionary = {}) -> void:
	var sys: Dictionary = state.get("systems", {})
	var em: Dictionary = sys.get("emergence", {})
	var events: Array = em.get("events", [])
	var kept: Array = []
	for e in events:
		if str(e.get("id", "")) == event_id:
			var done: Dictionary = applied_event.duplicate(true) if not applied_event.is_empty() else (e as Dictionary).duplicate(true)
			done["state"] = "handled"
			done["resolution"] = resolution
			done["resolved_by"] = by
			var hist: Array = em.get("history", [])
			hist.append(done)
			if hist.size() > 20:
				hist = hist.slice(hist.size() - 20, hist.size())
			em["history"] = hist
		else:
			kept.append(e)
	em["events"] = kept
	sys["emergence"] = em
	state["systems"] = sys

func find_event(state: Dictionary, event_id: String) -> Dictionary:
	var sys: Dictionary = state.get("systems", {})
	var events: Array = (sys.get("emergence", {}) as Dictionary).get("events", [])
	for e in events:
		if str(e.get("id", "")) == event_id:
			return e
	return {}

static func _find_resident(state: Dictionary, pid: String) -> Dictionary:
	for p in state.get("residents", []):
		if str(p.get("id", "")) == pid:
			return p
	return {}

## ─────────────────────────── ⑤ 共病 ───────────────────────────

## 生成期使用：给一个人两种障碍并合并表现。
## 返回可直接并进 resident 字典的字段。
static func comorbid_profile(seed_value: int, primary_id: String = "") -> Dictionary:
	var ids: Array = CB.all_ids()
	if ids.is_empty():
		CB.setup()
		ids = CB.all_ids()
	if ids.is_empty():
		return {"combo": [], "ok": false}
	var combo: Array = []
	if primary_id != "" and ids.has(primary_id):
		# 指定主障碍：先放主障碍，再从其余里按种子抽一个次障碍。
		combo = [{"id": primary_id, "weight": 1.0, "role": "primary"}]
		var others: Array = []
		for i in ids:
			if str(i) != primary_id:
				others.append(str(i))
		if not others.is_empty():
			var rng := RandomNumberGenerator.new()
			rng.seed = int(seed_value) ^ 0x5bd1e995
			combo.append({"id": str(others[rng.randi_range(0, others.size() - 1)]),
				"weight": 0.6, "role": "secondary"})
	else:
		# 未指定：交给 comorbidity 自己抽（它会按 60% 概率给次障碍）
		combo = CB.make_comorbid(seed_value, ids)
		# 保证至少两种：抽不出次障碍时按种子补一个不同的
		if combo.size() < 2 and ids.size() > 1:
			var rng2 := RandomNumberGenerator.new()
			rng2.seed = int(seed_value) * 31 + 7
			var first := str((combo[0] as Dictionary).get("id", ""))
			var pool2: Array = []
			for i in ids:
				if str(i) != first:
					pool2.append(str(i))
			if not pool2.is_empty():
				combo.append({"id": str(pool2[rng2.randi_range(0, pool2.size() - 1)]),
					"weight": 0.6, "role": "secondary"})
	if combo.size() < 2:
		return {"combo": combo, "ok": false}
	var built: Dictionary = CB.build_profile(combo)
	return {
		"ok": true,
		"combo": combo,
		"observable": CB.merged_observable(combo),
		"defense_weights": CB.merged_defense_weights(combo),
		"needs": CB.merged_needs(combo),
		"describe": CB.describe(combo),
		"dynamics": CB.dynamics(str((combo[0] as Dictionary).get("id", "")),
			str((combo[1] as Dictionary).get("id", ""))),
		"profile": built,
	}