extends RefCounted
## cbt_engine — 认知行为层（Beck 歪曲 + 自动思维）的共享逻辑。
##
## 数据：data/psyche/cbt.json（triggers/rebutters 全部是 DEFENCE_TAG_VOCABULARY
## 里的真实玩法事件标签——歪曲不是贴上去的设定，是从这个人经历过的事里长出来的）。
##
## 自主重构（NPC 自己完成，玩家只能通过对话/安排间接影响）：
##   每段结算后 update_person(p, tags, turn)：
##   - 触发标签出现 → 对应歪曲 strength += 0.12（被印证，沟回隆起）
##   - 反驳标签出现 → strength -= 0.10（被证据削弱，沟回变平）
##   - strength ≥ 0.35 且没有活跃自动思维 → 长出一条思维（确定性选模板）
##   - strength ≤ 0.15 → 思维淡出（重构完成，图谱上那条沟回真的变平）
## 存储：p["cbt_state"] = {"distortions": {id: {"strength","confirm","rebut"}},
##                        "thoughts": [{id,distortion,text,strength,last_turn}]}

const CBT_PATH := "res://data/psyche/cbt.json"

static var _table: Dictionary = {}

static func load_table() -> Dictionary:
	if not _table.is_empty():
		return _table
	var raw = JSON.parse_string(FileAccess.get_file_as_string(CBT_PATH))
	if raw == null:
		push_error("cbt_engine: cannot load " + CBT_PATH)
		return {}
	for d in (raw as Dictionary).get("distortions", []):
		_table[str(d.get("id", ""))] = d
	return _table

static func ensure_state(p: Dictionary) -> Dictionary:
	if not p.has("cbt_state"):
		p["cbt_state"] = {"distortions": {}, "thoughts": []}
	var st: Dictionary = p["cbt_state"]
	if not st.has("distortions"):
		st["distortions"] = {}
	if not st.has("thoughts"):
		st["thoughts"] = []
	return st

## 每段结算 / 面板对话后调用。tags=这一段这个人真实收到的事件标签。
static func update_person(p: Dictionary, tags: Array, turn: int) -> void:
	var table := load_table()
	if table.is_empty():
		return
	var st := ensure_state(p)
	var distortions: Dictionary = st["distortions"]
	for did in table:
		var d: Dictionary = table[did]
		if not distortions.has(did):
			distortions[did] = {"strength": 0.0, "confirm": 0, "rebut": 0}
		var ds: Dictionary = distortions[did]
		var hits := 0
		for t in d.get("triggers", []):
			if tags.has(str(t)):
				hits += 1
		var rebuts := 0
		for t in d.get("rebutters", []):
			if tags.has(str(t)):
				rebuts += 1
		if hits > 0:
			ds["strength"] = clampf(float(ds["strength"]) + 0.12 * minf(float(hits), 3.0), 0.0, 1.0)
			ds["confirm"] = int(ds["confirm"]) + hits
		if rebuts > 0:
			ds["strength"] = clampf(float(ds["strength"]) - 0.10 * minf(float(rebuts), 3.0), 0.0, 1.0)
			ds["rebut"] = int(ds["rebut"]) + rebuts
	# 自动思维：长出来 / 淡出去（确定性：种子=人 id+歪曲 id）
	var thoughts: Array = st["thoughts"]
	for did in table:
		var ds2: Dictionary = distortions.get(did, {})
		var s: float = float(ds2.get("strength", 0.0))
		var has_thought := false
		for th in thoughts:
			if str((th as Dictionary).get("distortion", "")) == did:
				has_thought = true
				break
		if s >= 0.35 and not has_thought:
			var templates: Array = (table[did] as Dictionary).get("thoughts", [])
			if templates.is_empty():
				continue
			var h := int(hash(str(p.get("id", "")) + "|" + did + "|" + str(turn)))
			var pick: String = str(templates[absi(h) % templates.size()])
			thoughts.append({"id": did + "_t" + str(turn), "distortion": did,
				"text": pick, "strength": s, "last_turn": turn})
		elif s <= 0.15 and has_thought:
			for i in range(thoughts.size() - 1, -1, -1):
				if str((thoughts[i] as Dictionary).get("distortion", "")) == did:
					thoughts.remove_at(i)
					break
		elif has_thought:
			for th in thoughts:
				if str((th as Dictionary).get("distortion", "")) == did:
					(th as Dictionary)["strength"] = s
					(th as Dictionary)["last_turn"] = turn

## 给图谱：歪曲强度表 + 活跃思维（面板/sim 都从这里读）
static func snapshot(p: Dictionary) -> Dictionary:
	var st: Dictionary = p.get("cbt_state", {})
	return {
		"distortions": (st.get("distortions", {}) as Dictionary).duplicate(true),
		"thoughts": (st.get("thoughts", []) as Array).duplicate(true),
	}
