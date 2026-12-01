extends RefCounted
## 技能成长系统。
##
## 设计依据（用户确认）：
##  - 技能是「对工作的熟悉程度」，可以积累
##  - 要有技能练习和成长路径
##  - 熟练度影响产出与失误率
##
## 每条技能：熟练度 0–100，分 5 级。做对应任务涨熟练度，久不做会缓慢退化。
## 等级不是抽象分数：它改变这块活的产出与出错概率，也改变角色对这类排班的接受度。

const SKILL_IDS := ["ration", "water", "maintenance", "archive", "care", "liaison"]

## 等级门槛与名称
const LEVELS := [
	{"min": 0, "name": "生手", "note": "要人带，容易出错"},
	{"min": 20, "name": "上手", "note": "能做，慢"},
	{"min": 40, "name": "熟手", "note": "能独立做"},
	{"min": 65, "name": "老手", "note": "做得快，能教人"},
	{"min": 85, "name": "行家", "note": "别人来问他"},
]

## 每次执行任务涨多少熟练度（基础值，乘以任务强度）
const GAIN_PER_TASK := 2.4
## 久不做每小时退化多少
const DECAY_PER_HOUR := 0.06

static func level_of(proficiency: float) -> Dictionary:
	var lv := LEVELS[0]
	for entry in LEVELS:
		if proficiency >= float(entry.min):
			lv = entry
	return lv

static func level_index(proficiency: float) -> int:
	var idx := 0
	for i in range(LEVELS.size()):
		if proficiency >= float(LEVELS[i].min):
			idx = i
	return idx

## 熟练度 → 产出倍率（0.55 到 1.45）
static func output_multiplier(proficiency: float) -> float:
	return clampf(0.55 + float(proficiency) / 100.0 * 0.90, 0.55, 1.45)

## 熟练度 → 失误率（0.22 到 0.01）
static func error_rate(proficiency: float) -> float:
	return clampf(0.22 - float(proficiency) / 100.0 * 0.21, 0.01, 0.22)

## 熟练度 → 对这类排班的接受度加成（越熟越愿意干）
static func acceptance_bonus(proficiency: float) -> float:
	return clampf(float(proficiency) / 100.0 * 0.22, 0.0, 0.22)

## 初始化一个人的技能档案
static func init_skills(skills: Array, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out := {}
	for id in SKILL_IDS:
		var base := 0.0
		if skills.has(id):
			# 初始专长：35–60，不是满级
			base = rng.randf_range(35.0, 60.0)
		else:
			# 非专长：0–15
			base = rng.randf_range(0.0, 15.0)
		out[id] = {"proficiency": snappedf(base, 0.1), "tasks_done": 0, "last_touched_hour": 0.0}
	return out

## 执行一次任务：涨熟练度
static func practice(skills: Dictionary, task_id: String, hours: float, current_hour: float) -> Dictionary:
	if not skills.has(task_id):
		return {"gained": 0.0, "level_up": false}
	var entry: Dictionary = skills[task_id]
	var before := float(entry.get("proficiency", 0.0))
	var gain := GAIN_PER_TASK * clampf(hours / 2.0, 0.5, 2.0)
	# 越接近满级涨得越慢
	var headroom := (100.0 - before) / 100.0
	gain *= (0.35 + 0.65 * headroom)
	entry["proficiency"] = snappedf(clampf(before + gain, 0.0, 100.0), 0.1)
	entry["tasks_done"] = int(entry.get("tasks_done", 0)) + 1
	entry["last_touched_hour"] = current_hour
	return {
		"gained": snappedf(gain, 0.1),
		"before": before,
		"after": float(entry["proficiency"]),
		"level_up": level_index(float(entry["proficiency"])) > level_index(before),
	}

## 时间流逝：久不练会退化
static func decay(skills: Dictionary, current_hour: float) -> Array:
	var decayed: Array = []
	for id in skills:
		var entry: Dictionary = skills[id]
		var last := float(entry.get("last_touched_hour", 0.0))
		var gap := current_hour - last
		if gap <= 6.0:
			continue
		var amount := (gap - 6.0) * DECAY_PER_HOUR
		var before := float(entry.get("proficiency", 0.0))
		entry["proficiency"] = snappedf(maxf(0.0, before - amount), 0.1)
		if float(entry["proficiency"]) < before:
			decayed.append({"skill": id, "lost": snappedf(before - float(entry["proficiency"]), 0.1)})
	return decayed

## 技能画像：给 UI 用
static func profile(skills: Dictionary) -> Array:
	var out: Array = []
	for id in SKILL_IDS:
		if not skills.has(id):
			continue
		var entry: Dictionary = skills[id]
		var prof := float(entry.get("proficiency", 0.0))
		var lv := level_of(prof)
		out.append({
			"id": id,
			"proficiency": snappedf(prof, 0.1),
			"level": int(level_index(prof)),
			"level_name": str(lv.name),
			"level_note": str(lv.note),
			"tasks_done": int(entry.get("tasks_done", 0)),
			"output_multiplier": snappedf(output_multiplier(prof), 0.01),
			"error_rate": snappedf(error_rate(prof), 0.01),
		})
	out.sort_custom(func(a, b): return float(a.proficiency) > float(b.proficiency))
	return out

## 成长路径：距离下一级还差多少、下一级叫什么
static func growth_path(proficiency: float) -> Dictionary:
	var idx := level_index(proficiency)
	if idx >= LEVELS.size() - 1:
		return {"at_max": true, "next_name": "", "remaining": 0.0, "progress": 1.0}
	var next: Dictionary = LEVELS[idx + 1]
	var cur_min := float(LEVELS[idx].min)
	var next_min := float(next.min)
	var remaining := next_min - proficiency
	var span := maxf(1.0, next_min - cur_min)
	return {
		"at_max": false,
		"next_name": str(next.name),
		"remaining": snappedf(remaining, 0.1),
		"progress": snappedf(clampf((proficiency - cur_min) / span, 0.0, 1.0), 0.01),
	}