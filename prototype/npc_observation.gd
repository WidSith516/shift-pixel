extends RefCounted
## npc_observation — 实时互相观察与认知（确定性）。
##
## 设计要点（用户要求）：
##  - NPC 的行为不只玩家看得到：同场的其他 NPC 也会看到，并形成对那个人的认知。
##  - 认知会反过来影响目击者自己的选择（靠近 / 回避 / 变冷），下一段就体现。
##  - 全部确定性：距离判定 + id 排序 + 哈希抽签，同一份输入永远得到同一份结果，
##    因此可以重放、可以在探针里断言。
##
## 数据结构：
##  observations: [{observer, subject, action, label, tick, dist, room}]
##  beliefs: {observer_id: {subject_id: {trust, impressions, last_tick, tags{}}}}
##  reactions: {observer_id: {subject_id: "seeks_out" | "warm" | "neutral" | "cold" | "avoids"}}

## 可见距离（米）：同屋 4.2m 内必然看见；走廊/隔壁 8m 内按朝向概率
const SEE_NEAR := 4.2
const SEE_FAR := 8.0
const FAR_CHANCE := 0.35

## 行为 → 认知影响（与 social_memory 的标签体系保持一致）
const ACT_WEIGHT := {
	"give_object": 0.55, "over_help": 0.30, "apologize": 0.45, "work_fast": 0.35,
	"eat_alone": -0.18, "silent_answer": -0.14, "go_quiet": -0.20,
	"raise_voice": -0.45, "laugh_wrong": -0.35, "refuse_help": -0.30,
	"stop_mid": -0.12, "turn_away": -0.16, "leave_room": -0.10,
	"stand_at_door": -0.08, "hands_shake": -0.05, "repeat_task": -0.06,
	"check_lock": -0.04, "sit_corner": -0.10, "stare_exit": -0.12,
	"work_slow": -0.16, "silent": -0.05,
}

static func init_belief() -> Dictionary:
	return {"trust": 0.0, "impressions": 0, "last_tick": -1, "tags": {}}

static func init_state() -> Dictionary:
	return {"observations": [], "beliefs": {}, "reactions": {}, "counters": {}}

## 一次观察 tick：谁看见了谁在做什么
## actors: {id: {position: Vector2, action: String, label: String, status: String}}
## room_of: {id: room_id}
## 返回新的 state（不修改入参，便于重放）
static func observe_tick(state: Dictionary, actors: Dictionary, room_of: Dictionary, tick: int) -> Dictionary:
	var st: Dictionary = state.duplicate(true)
	var ids: Array = actors.keys()
	ids.sort()  # 排序保证遍历顺序确定
	var obs: Array = st.get("observations", [])
	for oid in ids:
		var observer: Dictionary = actors[oid]
		var opos: Vector2 = observer.get("position", Vector2.ZERO)
		var oroom := str(room_of.get(oid, ""))
		for sid in ids:
			if sid == oid:
				continue
			var subject: Dictionary = actors[sid]
			var act := str(subject.get("action", ""))
			if act == "":
				continue
			var spos: Vector2 = subject.get("position", Vector2.ZERO)
			var dist := opos.distance_to(spos)
			if dist > SEE_FAR:
				continue
			var sroom := str(room_of.get(sid, ""))
			var near := dist <= SEE_NEAR
			var same_room := sroom != "" and sroom == oroom
			if not near:
				# 远处：只有同屋或相邻可见，且按确定性哈希抽签
				if not same_room:
					continue
				var h := absi((str(oid) + str(sid) + str(tick) + act).hash()) % 100
				if float(h) / 100.0 > FAR_CHANCE + (1.0 - dist / SEE_FAR) * 0.4:
					continue
			obs.append({"observer": str(oid), "subject": str(sid), "action": act,
				"label": str(subject.get("label", "")), "tick": tick,
				"dist": snappedf(dist, 0.01), "room": sroom})
			# 认知更新（确定性）
			_update_belief(st, str(oid), str(sid), act, tick)
	if obs.size() > 400:
		obs = obs.slice(obs.size() - 400, obs.size())
	st["observations"] = obs
	_recompute_reactions(st)
	return st

static func _update_belief(st: Dictionary, observer: String, subject: String, act: String, tick: int) -> void:
	var beliefs: Dictionary = st.get("beliefs", {})
	if not beliefs.has(observer):
		beliefs[observer] = {}
	var per: Dictionary = beliefs[observer]
	if not per.has(subject):
		per[subject] = init_belief()
	var b: Dictionary = per[subject]
	var w := float(ACT_WEIGHT.get(act, 0.0))
	# 同一件事看多了会"脱敏"：重复目击的权重递减（第 3 次起减半）
	var cnt := int((b.get("tags", {}) as Dictionary).get(act, 0))
	var scale := 1.0 if cnt < 2 else (0.5 if cnt < 5 else 0.2)
	b["trust"] = clampf(float(b.get("trust", 0.0)) + w * scale, -1.0, 1.0)
	b["impressions"] = int(b.get("impressions", 0)) + 1
	b["last_tick"] = tick
	var tags: Dictionary = b.get("tags", {})
	tags[act] = cnt + 1
	b["tags"] = tags
	per[subject] = b
	beliefs[observer] = per
	st["beliefs"] = beliefs

## 认知 → 反应倾向（供决策层读取）
static func _recompute_reactions(st: Dictionary) -> void:
	var beliefs: Dictionary = st.get("beliefs", {})
	var reactions: Dictionary = {}
	for observer in beliefs:
		var per: Dictionary = beliefs[observer]
		reactions[observer] = {}
		for subject in per:
			reactions[observer][subject] = stance(float((per[subject] as Dictionary).get("trust", 0.0)))
	st["reactions"] = reactions

## 信任值 → 姿态（与 social_memory.stance 同一套阈值，保证两处口径一致）
static func stance(trust: float) -> String:
	if trust <= -0.5:
		return "avoids"
	elif trust <= -0.2:
		return "cold"
	elif trust >= 0.5:
		return "seeks_out"
	elif trust >= 0.2:
		return "warm"
	return "neutral"

## 决策偏置：目击者自己下一步更愿意靠近 / 回避某人
## 返回 {subject_id: bias}，bias ∈ [-1, 1]（负=回避）
static func decision_bias(state: Dictionary, observer: String) -> Dictionary:
	var out: Dictionary = {}
	var reactions: Dictionary = (state.get("reactions", {}) as Dictionary).get(observer, {})
	for subject in reactions:
		var s := str(reactions[subject])
		var table := {"avoids": -1.0, "cold": -0.5, "neutral": 0.0,
			"warm": 0.5, "seeks_out": 1.0}
		out[str(subject)] = float(table.get(s, 0.0))
	return out

## 目击者对某人的一句话描述（给界面用，不暴露心理学术语）
static func describe(state: Dictionary, observer: String, subject: String) -> String:
	var per: Dictionary = ((state.get("beliefs", {}) as Dictionary).get(observer, {}) as Dictionary)
	if not per.has(subject):
		return ""
	var b: Dictionary = per[subject]
	var n := int(b.get("impressions", 0))
	if n == 0:
		return ""
	var tags: Dictionary = b.get("tags", {})
	var top := ""
	var top_n := 0
	for k in tags:
		if int(tags[k]) > top_n:
			top_n = int(tags[k])
			top = str(k)
	var verdict_table := {"seeks_out": "愿意靠近", "warm": "印象不错", "neutral": "说不上来",
		"cold": "有点躲着", "avoids": "尽量避开"}
	var verdict := str(verdict_table.get(stance(float(b.get("trust", 0.0))), "说不上来"))
	return "见过 %d 次%s · %s" % [n, ("（最常见：%s）" % top if top != "" else ""), verdict]

## 汇总：全场的观察计数（探针/界面共用）
static func totals(state: Dictionary) -> Dictionary:
	var obs: Array = state.get("observations", [])
	var by_subject: Dictionary = {}
	var by_observer: Dictionary = {}
	for o in obs:
		var d: Dictionary = o
		var s := str(d.get("subject", ""))
		var w := str(d.get("observer", ""))
		by_subject[s] = int(by_subject.get(s, 0)) + 1
		by_observer[w] = int(by_observer.get(w, 0)) + 1
	return {"observations": obs.size(), "by_subject": by_subject,
		"by_observer": by_observer,
		"beliefs": ((state.get("beliefs", {}) as Dictionary).size())}