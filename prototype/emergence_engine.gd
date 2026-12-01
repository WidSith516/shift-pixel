extends RefCounted
## 涌现底座：三因子张力检测 + 事件生成 + NPC 自主社交。
##
## 设计依据（用户确认）：
##  - 事件 = 需求 × 关系 × 位置 三因子张力检测
##  - 不是脚本写死，从角色状态自然涌出
##  - NPC 自主社交 + 关系演化
##  - 同时多个事件，只能选一个
##  - 无倒计时，但堆积恶化
##
## 核心公式：
##   张力 = 需求缺口 × 关系张力 × 位置邻近
##   三者缺一，事件不成立。
##   需求缺口大但两人不在同一空间 → 不会发生
##   两人贴在一起但关系好 → 不会发生
##   关系差但都不缺什么 → 不会发生

## ─────────── 需求状态 ───────────

## 每个 NPC 的实时需求（0-1，1 = 完全满足）
static func need_state(person: Dictionary, context: Dictionary) -> Dictionary:
	var stock: Dictionary = context.get("stock", {})
	var population: int = maxi(1, int(context.get("population", 1)))
	return {
		"food": clampf(float(stock.get("food", 0)) / float(population) / 2.0, 0.0, 1.0),
		"water": clampf(float(stock.get("water", 0)) / float(population) / 2.0, 0.0, 1.0),
		"rest": clampf(1.0 - float(person.get("fatigue", 30)) / 100.0, 0.0, 1.0),
		"recognition": clampf(float(person.get("trust", 50)) / 100.0, 0.0, 1.0),
		"contact": clampf(float(person.get("solidarity", 50)) / 100.0, 0.0, 1.0),
		"safety": clampf(1.0 - float(person.get("anger", 20)) / 100.0, 0.0, 1.0),
	}

## 需求缺口：0 = 满足，1 = 极度匮乏
static func need_deficit(needs: Dictionary) -> float:
	var total := 0.0
	var weights := {"food": 1.0, "water": 1.0, "rest": 0.8, "recognition": 0.6, "contact": 0.5, "safety": 0.7}
	var wsum := 0.0
	for k in weights:
		total += (1.0 - float(needs.get(k, 1.0))) * float(weights[k])
		wsum += float(weights[k])
	return clampf(total / maxf(1.0, wsum), 0.0, 1.0)

## ─────────── 关系张力 ───────────

## 两个人之间的关系张力：0 = 融洽，1 = 极度紧张
## 关系值 0-100，越高越好
static func relation_tension(rel_value: float, a: Dictionary, b: Dictionary) -> float:
	# 基础：关系值越低张力越高
	var base := clampf(1.0 - rel_value / 100.0, 0.0, 1.0)
	# 防御放大：双方有防御时，张力更高
	var a_def := _defense_intensity(a)
	var b_def := _defense_intensity(b)
	var boost := (a_def + b_def) * 0.35
	# 边界冲突：一方的边界正好被另一方踩到
	var boundary_clash := 0.0
	var a_bound := str(a.get("boundary", ""))
	var b_bound := str(b.get("boundary", ""))
	var a_pref := str(a.get("preference", "routine"))
	var b_pref := str(b.get("preference", "routine"))
	if a_pref == "quiet" and b_pref == "company":
		boundary_clash = 0.25
	elif a_pref == "company" and b_pref == "quiet":
		boundary_clash = 0.25
	return clampf(base * 0.65 + boost + boundary_clash, 0.0, 1.5)

static func _defense_intensity(person: Dictionary) -> float:
	var st: Dictionary = person.get("defense_state", {})
	var active: Dictionary = st.get("active", {})
	var total := 0.0
	for did in active:
		total += float((active[did] as Dictionary).get("intensity", 0.0))
	return clampf(total, 0.0, 1.5)

## ─────────── 位置邻近 ───────────

## 两个人是否在同一空间，或者能否互相看见
static func proximity(a: Dictionary, b: Dictionary, room_map: Dictionary) -> float:
	var a_room := str(a.get("current_room", a.get("room_id", "")))
	var b_room := str(b.get("current_room", b.get("room_id", "")))
	if a_room == "" or b_room == "":
		return 0.0
	if a_room == b_room:
		return 1.0
	# 相邻房间：0.4；同一层不同房间：0.1；不同层：0
	var a_info: Dictionary = room_map.get(a_room, {})
	var b_info: Dictionary = room_map.get(b_room, {})
	if a_info.is_empty() or b_info.is_empty():
		return 0.1
	if int(a_info.get("floor", 0)) != int(b_info.get("floor", 0)):
		return 0.0
	if _adjacent(a_info, b_info):
		return 0.4
	return 0.1

static func _adjacent(a: Dictionary, b: Dictionary) -> bool:
	var ra: Array = a.get("rect", [])
	var rb: Array = b.get("rect", [])
	if ra.size() != 4 or rb.size() != 4:
		return false
	var ax := float(ra[0]); var az := float(ra[1]); var aw := float(ra[2]); var ad := float(ra[3])
	var bx := float(rb[0]); var bz := float(rb[1]); var bw := float(rb[2]); var bd := float(rb[3])
	var pad := 0.6
	return not (ax + aw + pad < bx or bx + bw + pad < ax or az + ad + pad < bz or bz + bd + pad < az)

## ─────────── 三因子张力 ───────────

## 计算一对人的张力值
static func pair_tension(a: Dictionary, b: Dictionary, context: Dictionary) -> Dictionary:
	var room_map: Dictionary = context.get("room_map", {})
	var rel: float = float(context.get("relations", {}).get(str(a.get("id","")), {}).get(str(b.get("id","")), 50.0))
	var na: Dictionary = need_state(a, context)
	var nb: Dictionary = need_state(b, context)
	var da: float = need_deficit(na)
	var db: float = need_deficit(nb)
	var need_factor: float = maxf(da, db) * 0.5 + (da + db) * 0.25
	var rel_factor: float = relation_tension(rel, a, b)
	var prox: float = proximity(a, b, room_map)
	var tension: float = need_factor * rel_factor * prox * 2.5
	# 位置只是门槛，不是主因：同房时 proxim>0 是必要条件，但不应成为 dominant。
	# dominant 只在需求与关系之间选：谁贡献的张力更大。
	var dominant := "需求"
	if rel_factor > need_factor:
		dominant = "关系"
	# 位置因子低（不同房/不同层）时，标记为空间阻隔
	if prox < 0.5:
		dominant = "空间"
	return {
		"a": str(a.get("id", "")),
		"b": str(b.get("id", "")),
		"a_name": str(a.get("name", "")),
		"b_name": str(b.get("name", "")),
		"tension": snappedf(clampf(tension, 0.0, 1.0), 0.01),
		"need_factor": snappedf(need_factor, 0.01),
		"relation_factor": snappedf(rel_factor, 0.01),
		"proximity": snappedf(prox, 0.01),
		"dominant": dominant,
		"need_a": snappedf(da, 0.01),
		"need_b": snappedf(db, 0.01),
		"relation_value": snappedf(rel, 0.01),
		"same_room": prox >= 1.0,
	}

## 扫描全楼，找出所有高张力对
static func scan_tensions(roster: Array, context: Dictionary, threshold: float = 0.25) -> Array:
	var out: Array = []
	for i in range(roster.size()):
		for j in range(i + 1, roster.size()):
			var t: Dictionary = pair_tension(roster[i], roster[j], context)
			if float(t.tension) >= threshold:
				out.append(t)
	out.sort_custom(func(x, y): return float(x.tension) > float(y.tension))
	return out

## ─────────── 事件生成 ───────────

## 张力 → 事件。不同类型的关系张力产生不同类型的事件。
const EVENT_TEMPLATES := [
	{
		"id": "blocked_need",
		"label": "有人挡了路",
		"requires": {"dominant": "需求", "same_room": true},
		"event_text": "%s 要拿的东西被 %s 占着，两个人都不说话。",
		"severity": 0.5,
	},
	{
		"id": "boundary_clash",
		"label": "边界被踩",
		"requires": {"dominant": "关系", "same_room": true},
		"event_text": "%s 想靠近，%s 往后退了半步。",
		"severity": 0.6,
	},
	{
		"id": "misread",
		"label": "读错了意思",
		"requires": {"dominant": "关系"},
		"event_text": "%s 说了一句，%s 听成了另一句。",
		"severity": 0.45,
	},
	{
		"id": "competition",
		"label": "抢同一件东西",
		"requires": {"dominant": "需求", "same_room": true},
		"event_text": "%s 和 %s 同时伸手去拿最后一份。",
		"severity": 0.7,
	},
	{
		"id": "avoidance_standoff",
		"label": "绕着走",
		"requires": {"dominant": "位置"},
		"event_text": "%s 看见 %s 在走廊那头，转身走了另一条。",
		"severity": 0.4,
	},
	{
		"id": "withdrawal",
		"label": "不说话了",
		"requires": {"dominant": "关系"},
		"event_text": "%s 不再接 %s 的话。",
		"severity": 0.5,
	},
	{
		"id": "overhelp",
		"label": "帮过头了",
		"requires": {"dominant": "关系", "same_room": true},
		"event_text": "%s 抢着替 %s 干活，%s 站在旁边不知道手往哪放。",
		"severity": 0.35,
	},
]

## 从张力生成事件
static func tension_to_event(t: Dictionary) -> Dictionary:
	var candidates: Array = []
	for tpl in EVENT_TEMPLATES:
		var req: Dictionary = tpl.requires
		var ok := true
		if req.has("dominant") and str(req.dominant) != str(t.dominant):
			ok = false
		if req.has("same_room") and not bool(t.same_room):
			ok = false
		if ok:
			candidates.append(tpl)
	if candidates.is_empty():
		# 兜底：用通用模板
		candidates.append(EVENT_TEMPLATES[2])
	# 按张力选模板（确定性）
	var idx := int(float(t.tension) * 100.0) % candidates.size()
	var tpl: Dictionary = candidates[idx]
	var text_template := str(tpl.event_text)
	var text_args: Array = [str(t.a_name), str(t.b_name)]
	if text_template.count("%s") >= 3:
		text_args.append(str(t.b_name))
	return {
		"id": "%s_%s_%s" % [str(tpl.id), str(t.a), str(t.b)],
		"template": str(tpl.id),
		"label": str(tpl.label),
		"text": text_template % text_args,
		"severity": snappedf(float(tpl.severity) * float(t.tension) * 1.5, 0.01),
		"tension": float(t.tension),
		"a": str(t.a),
		"b": str(t.b),
		"dominant": str(t.dominant),
		"state": "pending",
		"created_tick": int(0),
		"age": 0,
	}

## 生成一批同时发生的事件（玩家只能选一个）
static func generate_concurrent(roster: Array, context: Dictionary, count: int = 3) -> Array:
	var tensions: Array = scan_tensions(roster, context, 0.20)
	var events: Array = []
	var used_pairs: Dictionary = {}
	for t in tensions:
		if events.size() >= count:
			break
		var key := "%s_%s" % [str(t.a), str(t.b)]
		if used_pairs.has(key):
			continue
		used_pairs[key] = true
		events.append(tension_to_event(t))
	# 张力不足时用低强度事件填充
	while events.size() < count:
		events.append({
			"id": "idle_%d" % events.size(),
			"template": "idle",
			"label": "没什么事",
			"text": "走廊里只有风机的声音。",
			"severity": 0.1,
			"tension": 0.0,
			"a": "", "b": "",
			"dominant": "",
			"state": "pending",
			"created_tick": 0,
			"age": 0,
		})
	return events

## ─────────── 堆积恶化 ───────────

## 未处理的事件会随年龄恶化
static func age_events(events: Array, ticks: int = 1) -> Array:
	var out: Array = []
	for e in events:
		if str(e.get("state", "")) == "pending":
			e["age"] = int(e.get("age", 0)) + ticks
			# 每 tick 恶化：severity 上升
			e["severity"] = snappedf(minf(1.0, float(e.get("severity", 0)) + 0.03 * float(ticks)), 0.01)
			# 超过 5 tick 自动按默认规则解决（恶化）
			if int(e.age) >= 5:
				e["state"] = "auto_resolved"
				e["resolution"] = "没人管，它自己变得更糟了"
		out.append(e)
	return out

## ─────────── NPC 自主社交 ───────────

## 每 tick 推进一次社交：相邻的人可能互动
## 返回本 tick 发生的社交事件
static func social_tick(roster: Array, context: Dictionary) -> Array:
	var room_map: Dictionary = context.get("room_map", {})
	var relations: Dictionary = context.get("relations", {})
	var out: Array = []
	for i in range(roster.size()):
		for j in range(i + 1, roster.size()):
			var a: Dictionary = roster[i]
			var b: Dictionary = roster[j]
			var prox: float = proximity(a, b, room_map)
			if prox < 1.0:
				continue
			var rel: float = float((relations.get(str(a.id), {}) as Dictionary).get(str(b.id), 50.0))
			# 互动概率：关系越好越可能聊，关系越差越可能冲突
			var rng := RandomNumberGenerator.new()
			rng.seed = int(str(a.id).hash()) + int(str(b.id).hash()) + int(context.get("tick", 0))
			var roll := rng.randf()
			var interaction := ""
			if rel >= 65 and roll < 0.35:
				interaction = "chat"
			elif rel <= 35 and roll < 0.30:
				interaction = "conflict"
			elif roll < 0.12:
				interaction = "avoid"
			if interaction == "":
				continue
			# 关系变化
			var delta := 0.0
			match interaction:
				"chat": delta = 3.0
				"conflict": delta = -5.0
				"avoid": delta = -1.5
			out.append({
				"a": str(a.id), "b": str(b.id),
				"a_name": str(a.name), "b_name": str(b.name),
				"interaction": interaction,
				"relation_delta": delta,
				"tick": int(context.get("tick", 0)),
			})
	return out

## 应用社交结果到关系矩阵
static func apply_social(relations: Dictionary, events: Array) -> Dictionary:
	var out: Dictionary = relations.duplicate(true)
	for e in events:
		var a := str(e.get("a", ""))
		var b := str(e.get("b", ""))
		var delta := float(e.get("relation_delta", 0.0))
		if not out.has(a):
			out[a] = {}
		if not out.has(b):
			out[b] = {}
		var cur_ab := float((out[a] as Dictionary).get(b, 50.0))
		var cur_ba := float((out[b] as Dictionary).get(a, 50.0))
		out[a][b] = clampf(cur_ab + delta, 0.0, 100.0)
		out[b][a] = clampf(cur_ba + delta, 0.0, 100.0)
	return out

## ─────────── 日程 ───────────

## 每个 NPC 在某个时刻应该在哪
## 简化：按任务分配 + 时间推进
static func schedule_position(person: Dictionary, hour: float, room_map: Dictionary) -> String:
	var tasks: Array = ["dining_kitchen", "maintenance", "archive", "common_court", "storage"]
	var base := int(abs(str(person.get("id", "")).hash())) % tasks.size()
	# 每 2 小时轮换一次
	var slot := int(hour / 2.0) % tasks.size()
	var room := str(tasks[(base + slot) % tasks.size()])
	if room_map.has(room):
		return room
	return str(tasks[base]) if room_map.has(str(tasks[base])) else ""