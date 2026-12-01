extends RefCounted
## 剧本数据包加载器。
##
## 约定：res://data/scenarios/*.json 每个文件是一个剧本，自动扫描，不需要改代码。
## 新增剧本 = 放一个新 JSON 进目录。
##
## 剧本决定：初始人数、初始物资、目标、讲解员事件强度与参数、世界生成参数。

const SCENARIO_DIR := "res://data/scenarios"
const REQUIRED_KEYS := ["id", "label", "roster", "starting_supplies", "objectives", "narrator"]

## 读到的剧本按 id 排序，保证 UI 顺序稳定
static func load_all() -> Array:
	var out: Array = []
	var dir := DirAccess.open(SCENARIO_DIR)
	if dir == null:
		return out
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if not dir.current_is_dir() and name.ends_with(".json"):
			var path := SCENARIO_DIR + "/" + name
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
			if parsed is Dictionary:
				var scenario: Dictionary = parsed
				scenario["_source"] = path
				if validate(scenario).is_empty():
					out.append(scenario)
		name = dir.get_next()
	dir.list_dir_end()
	out.sort_custom(func(a, b): return str(a.id) < str(b.id))
	return out

static func validate(scenario: Dictionary) -> Array:
	var issues: Array = []
	for key in REQUIRED_KEYS:
		if not scenario.has(key):
			issues.append("missing_key:%s" % key)
	if issues.is_empty():
		var roster: Dictionary = scenario.roster
		if int(roster.get("count", 0)) < 1:
			issues.append("roster_count_invalid")
		var supplies: Dictionary = scenario.starting_supplies
		var total := 0
		for k in supplies:
			total += int(supplies[k])
		if total <= 0:
			issues.append("no_starting_supplies")
		if not (scenario.objectives is Array) or (scenario.objectives as Array).is_empty():
			issues.append("no_objectives")
		var narrator: Dictionary = scenario.get("narrator", {})
		var rate := float(narrator.get("event_rate", -1.0))
		if rate < 0.0 or rate > 1.0:
			issues.append("event_rate_out_of_range")
	return issues

static func by_id(id: String) -> Dictionary:
	for s in load_all():
		if str(s.id) == id:
			return s
	return {}

## 剧本 → 生成器参数
static func world_params(scenario: Dictionary) -> Dictionary:
	var world: Dictionary = scenario.get("world", {})
	return {
		"floors": int(world.get("floors", 2)),
		"clusters_min": int(world.get("clusters_min", 3)),
		"clusters_max": int(world.get("clusters_max", 5)),
		"tier_area": world.get("tier_area", {}).duplicate(true),
	}

## 剧本 → 初始库存（按资源品类）
static func starting_supplies(scenario: Dictionary) -> Dictionary:
	var out := {}
	var src: Dictionary = scenario.get("starting_supplies", {})
	for k in src:
		out[str(k)] = int(src[k])
	return out

static func resident_count(scenario: Dictionary) -> int:
	var roster: Dictionary = scenario.get("roster", {})
	return clampi(int(roster.get("count", 8)),
		int(roster.get("min_count", 1)), int(roster.get("max_count", 12)))

## 讲解员事件强度：返回 0–1 的合成权重
static func narrator_intensity(scenario: Dictionary) -> float:
	var narrator: Dictionary = scenario.get("narrator", {})
	return clampf(float(narrator.get("intensity", 0.5)), 0.0, 1.0)

static func narrator_rate(scenario: Dictionary) -> float:
	var narrator: Dictionary = scenario.get("narrator", {})
	return clampf(float(narrator.get("event_rate", 0.5)), 0.0, 1.0)