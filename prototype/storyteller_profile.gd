extends RefCounted
## 存档内的讲解员/叙事者协议。
## 讲解员不改规则，只决定事件关注权重、提示密度和文字语气。
## 每个存档持有一份 profile，段末根据真实状态演化并随存档恢复。

const PROFILE_SCHEMA := "exhaustion_line_storyteller_v1"

const PRESETS := {
	"steady": {
		"id": "steady",
		"label": "冷静记录",
		"style": "先写看见的事，再把判断留在后面。句子短，不替玩家收尾。",
		"intervention": 0.42,
		"event_rate": 0.45,
		"intensity": 0.48,
		"weights": {"shortage": 0.62, "conflict": 0.38, "institution": 0.52, "care": 0.34},
		"opening": "我只记下眼前这一页。下一页会由你的安排写成。"
	},
	"survival": {
		"id": "survival",
		"label": "供给值守",
		"style": "先看余量与短缺，再提示可能延续的后果；不替玩家决定。",
		"intervention": 0.56,
		"event_rate": 0.58,
		"intensity": 0.62,
		"weights": {"shortage": 0.86, "conflict": 0.34, "institution": 0.42, "care": 0.46},
		"opening": "水和食物各够几段？先把这个数记下来。"
	},
	"witness": {
		"id": "witness",
		"label": "现场观察",
		"style": "留意关系、动作和没有进入记录的部分；不把沉默当作答案。",
		"intervention": 0.48,
		"event_rate": 0.52,
		"intensity": 0.56,
		"weights": {"shortage": 0.48, "conflict": 0.78, "institution": 0.48, "care": 0.72},
		"opening": "先看他们如何经过彼此。记录里空着的地方，也算一种痕迹。"
	},
	"audit": {
		"id": "audit",
		"label": "交接复核",
		"style": "沿着来源与责任核对差额；证据没有抵达的地方，先留白。",
		"intervention": 0.36,
		"event_rate": 0.40,
		"intensity": 0.52,
		"weights": {"shortage": 0.58, "conflict": 0.42, "institution": 0.82, "care": 0.28},
		"opening": "每个数字都从某处来。找不到来源的，暂时不要替它补上。"
	}
}

static func presets() -> Array:
	return PRESETS.values()

static func default_profile(seed_value: int = 0) -> Dictionary:
	var keys := ["steady", "survival", "witness", "audit"]
	var index := absi(seed_value) % keys.size() if seed_value != 0 else 0
	return normalize(PRESETS[keys[index]].duplicate(true))

static func from_scenario(raw: Dictionary, seed_value: int = 0) -> Dictionary:
	var source := raw.duplicate(true)
	var preset_id := str(source.get("preset", source.get("id", "")))
	var base: Dictionary = PRESETS.get(preset_id, default_profile(seed_value)).duplicate(true)
	for key in ["id", "label", "style", "opening", "intervention", "event_rate", "intensity"]:
		if source.has(key):
			base[key] = source[key]
	var source_weights: Dictionary = source.get("weights", source.get("params", {}))
	var weights: Dictionary = base.get("weights", {}).duplicate(true)
	for key in ["shortage", "conflict", "institution", "care"]:
		var legacy: String = key + "_pressure"
		if source_weights.has(key):
			weights[key] = source_weights[key]
		elif source_weights.has(legacy):
			weights[key] = source_weights[legacy]
	base["weights"] = weights
	base["source_scenario"] = str(source.get("source_scenario", ""))
	return normalize(base)

static func normalize(raw: Dictionary) -> Dictionary:
	var out := raw.duplicate(true)
	if str(out.get("schema", "")) == "":
		out["schema"] = PROFILE_SCHEMA
	if str(out.get("id", "")) == "":
		out["id"] = "steady"
	if str(out.get("label", "")) == "":
		out["label"] = "冷静记录"
	if str(out.get("style", "")) == "":
		out["style"] = "先写看见的事，再把判断留在后面。句子短，不替玩家收尾。"
	if str(out.get("opening", "")) == "":
		out["opening"] = "我只记下眼前这一页。下一页会由你的安排写成。"
	out["intervention"] = clampf(float(out.get("intervention", 0.45)), 0.0, 1.0)
	out["event_rate"] = clampf(float(out.get("event_rate", 0.45)), 0.0, 1.0)
	out["intensity"] = clampf(float(out.get("intensity", 0.5)), 0.0, 1.0)
	var weights: Dictionary = out.get("weights", {})
	for key in ["shortage", "conflict", "institution", "care"]:
		weights[key] = clampf(float(weights.get(key, 0.5)), 0.0, 1.0)
	out["weights"] = weights
	if not out.has("turn"):
		out["turn"] = 0
	if not out.has("phase"):
		out["phase"] = "opening"
	if not out.has("history"):
		out["history"] = []
	if not out.has("last_hint"):
		out["last_hint"] = str(out.get("opening", ""))
	return out

static func label(profile: Dictionary) -> String:
	return str(normalize(profile).get("label", "讲解员"))

static func hint(profile: Dictionary, state: Dictionary) -> String:
	var p := normalize(profile)
	var stock: Dictionary = state.get("stock", {})
	var alive := 0
	var sick := 0
	var fatigue := 0
	for person in state.get("residents", []):
		if bool(person.get("dead", false)):
			continue
		alive += 1
		fatigue += int(person.get("fatigue", 0))
		if bool(person.get("sick", false)):
			sick += 1
	var food_runway := int(floor(float(stock.get("food", 0)) / float(maxi(1, alive))))
	var water_runway := int(floor(float(stock.get("water", 0)) / float(maxi(1, alive))))
	if food_runway <= 1 or water_runway <= 1:
		return "先处理供给：当前安全线约为饭 %d 段 / 水 %d 段。" % [maxi(0, food_runway), maxi(0, water_runway)]
	if sick > 0:
		return "有 %d 人已经病弱。安排前先看谁能休息，别把缺口继续往下推。" % sick
	if alive > 0 and float(fatigue) / float(alive) >= 65.0:
		return "平均疲劳正在抬高。今天最便宜的补救，可能是让一个人停下来。"
	var pending: Array = ((state.get("systems", {}) as Dictionary).get("emergence", {}) as Dictionary).get("events", [])
	if pending is Array and not (pending as Array).is_empty():
		return "现场已经有待处理的事。先选一件看清事实，再决定是否介入。"
	return str(p.get("last_hint", p.get("opening", "先看眼前能做的事。")))

static func advance(profile: Dictionary, state: Dictionary, report_turn: int) -> Dictionary:
	var p := normalize(profile)
	var stock: Dictionary = state.get("stock", {})
	var residents: Array = state.get("residents", [])
	var alive := 0
	var fatigue_sum := 0
	for person in residents:
		if bool(person.get("dead", false)):
			continue
		alive += 1
		fatigue_sum += int(person.get("fatigue", 0))
	var average_fatigue := float(fatigue_sum) / float(maxi(1, alive))
	var weights: Dictionary = p.get("weights", {}).duplicate(true)
	var shortage := 0.0
	if alive > 0:
		shortage = clampf(1.0 - minf(float(stock.get("food", 0)), float(stock.get("water", 0))) / float(alive * 2), 0.0, 1.0)
	var pressure := clampf(shortage * 0.55 + average_fatigue / 100.0 * 0.25 + int(state.get("unserved", 0)) / 8.0 * 0.20, 0.0, 1.0)
	weights["shortage"] = clampf(float(weights.get("shortage", 0.5)) * 0.78 + pressure * 0.22, 0.0, 1.0)
	weights["conflict"] = clampf(float(weights.get("conflict", 0.5)) + float(state.get("overreach", 0)) * 0.015, 0.0, 1.0)
	weights["institution"] = clampf(float(weights.get("institution", 0.5)) + float(state.get("scrutiny", 0)) / 100.0 * 0.12, 0.0, 1.0)
	weights["care"] = clampf(float(weights.get("care", 0.5)) + float(state.get("mutual_aid", 0)) / 20.0 * 0.10, 0.0, 1.0)
	p["weights"] = weights
	p["event_rate"] = clampf(float(p.get("event_rate", 0.45)) + (pressure - 0.5) * 0.10, 0.15, 0.95)
	p["intensity"] = clampf(float(p.get("intensity", 0.5)) + (pressure - 0.5) * 0.08, 0.20, 0.95)
	p["turn"] = report_turn
	p["phase"] = "pressure" if pressure >= 0.62 else ("watch" if pressure >= 0.35 else "calm")
	p["last_hint"] = hint(p, state)
	var history: Array = p.get("history", [])
	history.append({"turn": report_turn, "phase": str(p["phase"]), "hint": str(p["last_hint"])})
	if history.size() > 12:
		history = history.slice(history.size() - 12, history.size())
	p["history"] = history
	return p
