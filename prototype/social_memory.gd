extends RefCounted
## 社交内容与心智模型：NPC 之间发生什么、如何被记住、如何变成谣传。
##
## 设计依据（用户确认）：
##  - 先让行为发生，周围人有记忆且可观察
##  - 出现谣传和舆情
##  - 社交内容和心智模型先完整搭建
##  - 冲突信息「全靠观察」，不给数值
##  - 只外显表现，不客观阐述
##
## 三层结构：
##   行为层：谁在什么地方做了什么
##   记忆层：谁看见了、记住了什么、记得多准
##   传播层：记忆如何变成说法、说法如何变成谣传

## ─────────── 行为层 ───────────

## 一次可观察的行为（别人能看到的最小单位）
## 不含任何心理阐释
const OBSERVABLE_ACTS := {
	"leave_room": {"label": "走出去", "witness_range": 1},
	"stop_mid": {"label": "停住", "witness_range": 1},
	"turn_away": {"label": "转身", "witness_range": 1},
	"stand_at_door": {"label": "站在门口不进去", "witness_range": 1},
	"hands_shake": {"label": "手在抖", "witness_range": 1},
	"repeat_task": {"label": "重做一遍", "witness_range": 1},
	"check_lock": {"label": "拉门锁", "witness_range": 1},
	"eat_alone": {"label": "一个人吃饭", "witness_range": 2},
	"silent_answer": {"label": "没接话", "witness_range": 1},
	"give_object": {"label": "递东西", "witness_range": 1},
	"raise_voice": {"label": "音量变大", "witness_range": 2},
	"go_quiet": {"label": "突然不说话", "witness_range": 1},
	"work_fast": {"label": "做得很快", "witness_range": 1},
	"work_slow": {"label": "做得很慢", "witness_range": 1},
	"stare_exit": {"label": "看着出口", "witness_range": 1},
	"sit_corner": {"label": "坐到角落", "witness_range": 1},
	"refuse_help": {"label": "说不用", "witness_range": 1},
	"over_help": {"label": "抢着干别人的活", "witness_range": 2},
	"apologize": {"label": "道歉", "witness_range": 1},
	"laugh_wrong": {"label": "在不该笑的时候笑", "witness_range": 2},
}

## 一次行为的完整记录
static func make_act(who: Dictionary, act_id: String, where_room: String, tick: int,
		target: Dictionary = {}) -> Dictionary:
	var tpl: Dictionary = OBSERVABLE_ACTS.get(act_id, {})
	return {
		"id": "act_%s_%d_%s" % [str(who.get("id", "")), tick, act_id],
		"who": str(who.get("id", "")),
		"who_name": str(who.get("name", "")),
		"act": act_id,
		"label": str(tpl.get("label", act_id)),
		"room": where_room,
		"tick": tick,
		"target": str(target.get("id", "")),
		"target_name": str(target.get("name", "")),
		"witness_range": int(tpl.get("witness_range", 1)),
	}

## ─────────── 记忆层 ───────────

## 每个人一份记忆：他看见过什么、记得多准
static func init_memory() -> Dictionary:
	return {
		"entries": [],
		"distortions": 0,
	}

## 目击：谁能看到这个行为
## 同房间的人 100% 看到；隔壁房间的人 40% 听到
static func witness(act: Dictionary, roster: Array, room_of: Dictionary, adjacency: Dictionary) -> Array:
	var out: Array = []
	var act_room := str(act.get("room", ""))
	for p in roster:
		var pid := str(p.get("id", ""))
		if pid == str(act.get("who", "")):
			continue
		var proom := str(room_of.get(pid, ""))
		var chance := 0.0
		if proom == act_room:
			chance = 1.0
		elif (adjacency.get(act_room, []) as Array).has(proom):
			chance = 0.4
		if chance <= 0.0:
			continue
		# 确定性判定（用 id 与 tick 的哈希，保证可重放）
		var h: int = abs((pid + str(act.get("tick", 0)) + str(act.get("id", ""))).hash()) % 100
		if float(h) / 100.0 < chance:
			out.append(pid)
	return out

## 一个人记住一个行为
## 记忆会失真：细节保留，时间模糊，因果被补上
static func remember(memory: Dictionary, act: Dictionary, tick: int) -> Dictionary:
	var entry := {
		"act_id": str(act.get("id", "")),
		"who_name": str(act.get("who_name", "")),
		"label": str(act.get("label", "")),
		"room": str(act.get("room", "")),
		"tick": tick,
		"age": 0,
		"accuracy": 1.0,
		"retellings": 0,
	}
	var entries: Array = memory.get("entries", [])
	entries.append(entry)
	memory["entries"] = entries
	return memory

## 记忆随时间失真
static func age_memory(memory: Dictionary, ticks: int) -> Dictionary:
	var entries: Array = memory.get("entries", [])
	for e in entries:
		e["age"] = int(e.get("age", 0)) + ticks
		# 越老越不准
		var decay := 0.04 * float(ticks)
		e["accuracy"] = snappedf(maxf(0.3, float(e.get("accuracy", 1.0)) - decay), 0.01)
	# 只保留最近 20 条
	if entries.size() > 20:
		memory["entries"] = entries.slice(entries.size() - 20, entries.size())
	else:
		memory["entries"] = entries
	return memory

## ─────────── 传播层 ───────────

## 一个说法：从记忆变成话
## 关键：说法会变形，不是原样传递
static func memory_to_saying(entry: Dictionary, speaker: Dictionary) -> Dictionary:
	var accuracy := float(entry.get("accuracy", 1.0))
	var label := str(entry.get("label", ""))
	var who := str(entry.get("who_name", ""))
	# 准确度决定说法形态
	var saying := ""
	var distortion := ""
	if accuracy >= 0.85:
		saying = "%s 在%s %s。" % [who, _room_label(str(entry.get("room", ""))), label]
		distortion = "none"
	elif accuracy >= 0.6:
		saying = "%s 好像在%s %s。" % [who, _room_label(str(entry.get("room", ""))), label]
		distortion = "hedged"
	elif accuracy >= 0.4:
		saying = "听说 %s 在%s有点不对劲。" % [who, _room_label(str(entry.get("room", "")))]
		distortion = "vague"
	else:
		saying = "有人说 %s 出事了。" % who
		distortion = "alarmist"
	return {
		"id": "say_%s_%d" % [str(speaker.get("id", "")), int(entry.get("tick", 0))],
		"speaker": str(speaker.get("id", "")),
		"speaker_name": str(speaker.get("name", "")),
		"about": str(entry.get("who_name", "")),
		"text": saying,
		"distortion": distortion,
		"accuracy": accuracy,
		"source_act": str(entry.get("act_id", "")),
		"tick": int(entry.get("tick", 0)),
	}

static func _room_label(rid: String) -> String:
	var m := {"dining_kitchen":"餐厨","storage":"储物","maintenance":"维护","archive":"档案",
		"display":"展示","maker":"制作","lounge":"会客","reading":"阅读","movement":"活动",
		"common_court":"公共厅","interview_a":"访谈 A","interview_b":"访谈 B","corridor":"走廊","rest":"休息区"}
	return str(m.get(rid, rid))

## ─────────── 谣传 ───────────

## 谣传：一个说法被多人重复后形成
static func init_rumor(saying: Dictionary) -> Dictionary:
	return {
		"id": "rumor_%s" % str(saying.get("id", "")),
		"about": str(saying.get("about", "")),
		"text": str(saying.get("text", "")),
		"speakers": [str(saying.get("speaker", ""))],
		"count": 1,
		"distortion": str(saying.get("distortion", "")),
		"accuracy": float(saying.get("accuracy", 1.0)),
		"first_tick": int(saying.get("tick", 0)),
		"last_tick": int(saying.get("tick", 0)),
		"state": "saying",
	}

## 同一个人的类似说法会合并成谣传
static func merge_sayings(sayings: Array) -> Array:
	var by_about: Dictionary = {}
	for s in sayings:
		var about := str(s.get("about", ""))
		if not by_about.has(about):
			by_about[about] = []
		(by_about[about] as Array).append(s)
	var out: Array = []
	for about in by_about:
		var group: Array = by_about[about]
		if group.size() < 2:
			continue
		var first: Dictionary = group[0]
		var texts: Array = []
		var accs: Array = []
		var speakers: Array = []
		for g in group:
			texts.append(str(g.get("text", "")))
			accs.append(float(g.get("accuracy", 1.0)))
			speakers.append(str(g.get("speaker", "")))
		var avg_acc: float = 0.0
		for a in accs:
			avg_acc += float(a)
		avg_acc = avg_acc / float(accs.size())
		# 谣传比单个说法更不准、更夸张
		out.append({
			"id": "rumor_%s" % about,
			"about": about,
			"text": _escalate(str(first.get("text", ""))),
			"speakers": speakers,
			"count": group.size(),
			"distortion": "escalated",
			"accuracy": snappedf(maxf(0.2, avg_acc - 0.15), 0.01),
			"first_tick": int(first.get("tick", 0)),
			"last_tick": int(first.get("tick", 0)),
			"state": "rumor",
		})
	return out

static func _escalate(text: String) -> String:
	# 谣传的变形：加不确定词，加严重性
	if text.contains("出事了"):
		return "听说出大事了。"
	if text.contains("不对劲"):
		return "听说 %s" % text.replace("听说 ", "").replace("有点不对劲", "出事了")
	return "大家都在传：" + text

## ─────────── 舆情 ───────────

## 舆情：一个谣传被足够多人重复后形成公共压力
static func to_public_opinion(rumors: Array, threshold: int = 3) -> Array:
	var out: Array = []
	for r in rumors:
		if int(r.get("count", 0)) < threshold:
			continue
		out.append({
			"id": "po_%s" % str(r.get("about", "")),
			"about": str(r.get("about", "")),
			"text": str(r.get("text", "")),
			"spread": int(r.get("count", 0)),
			"accuracy": float(r.get("accuracy", 0.5)),
			"pressure": snappedf(clampf(float(r.get("count", 0)) / 6.0, 0.0, 1.0), 0.01),
			"state": "public_opinion",
		})
	return out

## ─────────── 心智模型 ───────────

## 一个人对另一个人的心智模型
## 不是「真实关系值」，是他以为的
static func init_mental_model() -> Dictionary:
	return {
		"beliefs": {},
	}

## 更新心智模型：基于看见的行为
static func update_belief(model: Dictionary, about_id: String, about_name: String,
		act_label: String, positive: bool) -> Dictionary:
	var beliefs: Dictionary = model.get("beliefs", {})
	if not beliefs.has(about_id):
		beliefs[about_id] = {
			"name": about_name,
			"impression": 0.0,
			"evidence": [],
			"last_seen_tick": 0,
		}
	var b: Dictionary = beliefs[about_id]
	b["impression"] = snappedf(clampf(float(b.get("impression", 0.0)) + (0.1 if positive else -0.1), -1.0, 1.0), 0.01)
	var ev: Array = b.get("evidence", [])
	ev.append(act_label)
	if ev.size() > 8:
		ev = ev.slice(ev.size() - 8, ev.size())
	b["evidence"] = ev
	beliefs[about_id] = b
	model["beliefs"] = beliefs
	return model

## 心智模型 → 别人看到的「他怎么看那个人」
## 只给行为，不给数值
static func belief_to_behavior(model: Dictionary, about_id: String) -> String:
	var beliefs: Dictionary = model.get("beliefs", {})
	if not beliefs.has(about_id):
		return "neutral"
	var b: Dictionary = beliefs[about_id]
	var imp := float(b.get("impression", 0.0))
	if imp <= -0.5:
		return "avoids"
	elif imp <= -0.2:
		return "cold"
	elif imp >= 0.5:
		return "seeks_out"
	elif imp >= 0.2:
		return "warm"
	return "neutral"

## ─────────── 完整社交 tick ───────────

## 一个 tick 的完整社交推进
## 返回：行为、目击、记忆、说法、谣传
static func social_tick_full(roster: Array, room_of: Dictionary, adjacency: Dictionary,
		memories: Dictionary, models: Dictionary, tick: int) -> Dictionary:
	var acts: Array = []
	var witnesses: Dictionary = {}
	var sayings: Array = []

	# 1. 每个 NPC 产生 0–1 个行为
	var rng := RandomNumberGenerator.new()
	rng.seed = tick * 7919 + roster.size()
	for p in roster:
		var pid := str(p.get("id", ""))
		var room := str(room_of.get(pid, ""))
		if room == "":
			continue
		# 从该角色的防御状态决定行为倾向
		var act_ids := _acts_for_person(p)
		if act_ids.is_empty():
			continue
		var pick := str(act_ids[rng.randi_range(0, act_ids.size() - 1)])
		var act := make_act(p, pick, room, tick)
		acts.append(act)
		# 2. 目击
		var ws := witness(act, roster, room_of, adjacency)
		witnesses[str(act.id)] = ws
		# 3. 记忆
		for wid in ws:
			if not memories.has(str(wid)):
				memories[str(wid)] = init_memory()
			memories[str(wid)] = remember(memories[str(wid)], act, tick)
			# 4. 更新心智模型
			if not models.has(str(wid)):
				models[str(wid)] = init_mental_model()
			var positive: bool = pick in ["give_object", "over_help", "apologize", "work_fast"]
			models[str(wid)] = update_belief(models[str(wid)], str(act.who), str(act.who_name),
				str(act.label), positive)
		# 5. 目击者会转述
		for wid in ws:
			var mem: Dictionary = memories.get(str(wid), init_memory())
			var entries: Array = mem.get("entries", [])
			if entries.is_empty():
				continue
			var last: Dictionary = entries[entries.size() - 1]
			var speaker: Dictionary = {}
			for q in roster:
				if str(q.get("id", "")) == str(wid):
					speaker = q
					break
			if not speaker.is_empty():
				sayings.append(memory_to_saying(last, speaker))
	return {
		"tick": tick,
		"acts": acts,
		"witnesses": witnesses,
		"sayings": sayings,
		"memories": memories,
		"models": models,
	}

static func _acts_for_person(p: Dictionary) -> Array:
	var out: Array = []
	var st: Dictionary = p.get("defense_state", {})
	var active: Dictionary = st.get("active", {})
	for did in active:
		match str(did):
			"avoidance": out.append_array(["turn_away", "leave_room", "stand_at_door"])
			"checking": out.append_array(["check_lock", "repeat_task"])
			"numbing": out.append_array(["silent_answer", "go_quiet"])
			"scanning": out.append_array(["stare_exit", "sit_corner"])
			"distancing": out.append_array(["silent_answer", "go_quiet"])
			"acting_out": out.append_array(["raise_voice", "silent_answer"])
			"somatizing": out.append_array(["hands_shake", "work_slow"])
			"denial": out.append_array(["work_fast", "silent_answer"])
			"reaction_formation": out.append_array(["over_help", "give_object"])
			"humor": out.append_array(["laugh_wrong"])
			"devaluation_of_self": out.append_array(["apologize"])
			"intellectualizing": out.append_array(["silent_answer", "work_slow"])
			"omnipotence": out.append_array(["over_help", "refuse_help"])
			"passive_aggression": out.append_array(["work_slow", "silent_answer"])
			"idealization": out.append_array(["give_object", "over_help"])
			"devaluation": out.append_array(["turn_away", "refuse_help"])
			"turning_against_self": out.append_array(["apologize", "hands_shake"])
			"projective_identification": out.append_array(["raise_voice", "turn_away"])
			"projective_identification_weak": out.append_array(["apologize", "silent_answer"])
			"social_smiling": out.append_array(["laugh_wrong", "give_object"])
			"suppression": out.append_array(["work_fast", "go_quiet"])
	# 没有防御：普通行为
	if out.is_empty():
		out.append_array(["work_fast", "work_slow", "eat_alone", "give_object"])
	return out

## ─────────── 玩家能看到的 ───────────

## 玩家在某个位置能看到什么
## 只给可观察的行为与说法，不给数值
static func observable_at(room: String, acts: Array, sayings: Array, player_room: String,
		adjacency: Dictionary) -> Dictionary:
	var visible_acts: Array = []
	for a in acts:
		if str(a.get("room", "")) == player_room:
			visible_acts.append(a)
	var audible: Array = []
	if (adjacency.get(player_room, []) as Array).size() > 0:
		for a in acts:
			if (adjacency.get(player_room, []) as Array).has(str(a.get("room", ""))):
				audible.append({"label": str(a.get("label", "")), "room": str(a.get("room", "")), "kind": "sound"})
	var heard_sayings: Array = []
	for s in sayings:
		heard_sayings.append({"speaker": str(s.get("speaker_name", "")), "text": str(s.get("text", ""))})
	return {
		"visible": visible_acts,
		"audible": audible,
		"sayings": heard_sayings,
		"note": "你看得到的只有这些。其他房间发生的事，你只能从别人嘴里听到。",
	}