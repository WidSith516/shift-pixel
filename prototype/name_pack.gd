extends RefCounted
## 姓名包加载与生成。
##
## 约定：res://data/names/*.json 每个文件是一个文化包，自动扫描。
## 新增文化 = 放一个新 JSON 进目录，不改代码。
##
## 每个包提供：姓氏表、名表（男/女/中性）、拼合格式、三层称号（体制/同伴/正式）、呼号模式。
## 同一个人在不同场合被叫不同的名字——这本身是信息。

const NAME_DIR := "res://data/names"
const REQUIRED_KEYS := ["culture", "surnames", "given_neutral", "format"]

var packs: Array = []
var rng := RandomNumberGenerator.new()

func setup(seed_value: int) -> void:
	rng.seed = seed_value ^ 0x9e3779b9
	packs = load_all()

static func load_all() -> Array:
	var out: Array = []
	var dir := DirAccess.open(NAME_DIR)
	if dir == null:
		return out
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if not dir.current_is_dir() and name.ends_with(".json"):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(NAME_DIR + "/" + name))
			if parsed is Dictionary and validate(parsed).is_empty():
				out.append(parsed)
		name = dir.get_next()
	dir.list_dir_end()
	# 按权重降序，权重相同按 culture 名排序，保证确定性
	out.sort_custom(func(a, b):
		var wa := float(a.get("weight", 1.0))
		var wb := float(b.get("weight", 1.0))
		if absf(wa - wb) > 0.0001:
			return wa > wb
		return str(a.culture) < str(b.culture))
	return out

static func validate(pack: Dictionary) -> Array:
	var issues: Array = []
	for key in REQUIRED_KEYS:
		if not pack.has(key):
			issues.append("missing_key:%s" % key)
	if issues.is_empty():
		if (pack.surnames as Array).is_empty():
			issues.append("empty_surnames")
		if (pack.given_neutral as Array).is_empty():
			issues.append("empty_given")
		if not str(pack.format).contains("{surname}") and not str(pack.format).contains("{given}"):
			issues.append("format_missing_placeholders")
	return issues

## 按权重挑一个文化包
func pick_pack() -> Dictionary:
	if packs.is_empty():
		return {}
	var total := 0.0
	for p in packs:
		total += float(p.get("weight", 1.0))
	if total <= 0.0:
		return packs[0]
	var roll := rng.randf() * total
	var cursor := 0.0
	for p in packs:
		cursor += float(p.get("weight", 1.0))
		if roll <= cursor:
			return p
	return packs[packs.size() - 1]

## 生成一个人名，返回结构化结果（含三层称号与呼号）
func make_person_name(gender: String = "") -> Dictionary:
	var pack := pick_pack()
	if pack.is_empty():
		return {"display": "无姓名", "culture": "none", "surname": "", "given": "", "call_sign": "", "titles": {}}
	var surname: String = str(_pick(pack.surnames))
	var given_pool: Array = pack.get("given_neutral", [])
	if gender == "male" and pack.has("given_male"):
		given_pool = pack.given_male
	elif gender == "female" and pack.has("given_female"):
		given_pool = pack.given_female
	elif gender == "male" and pack.has("given_male"):
		given_pool = pack.given_male
	var given: String = str(_pick(given_pool))
	var fmt: String = str(pack.format)
	var display := fmt.replace("{surname}", surname).replace("{given}", given)
	var given_short := given.substr(0, mini(1, given.length()))
	var surname_short := surname.substr(0, mini(1, surname.length()))
	# 呼号
	var call_sign := ""
	var patterns: Array = pack.get("call_sign_pattern", ["R-{nn}"])
	if not patterns.is_empty():
		var pat: String = str(_pick(patterns))
		call_sign = pat.replace("{surname}", surname) \
			.replace("{given_short}", given_short) \
			.replace("{surname_short}", surname_short) \
			.replace("{n}", str(rng.randi_range(1, 9))) \
			.replace("{nn}", "%02d" % rng.randi_range(1, 99))
	# 三层称号：同一个人在不同场合被叫不同名字
	var titles: Dictionary = {}
	var raw_titles: Dictionary = pack.get("titles", {})
	for layer in raw_titles:
		var options: Array = raw_titles[layer]
		if options.is_empty():
			continue
		var t: String = str(_pick(options))
		titles[layer] = t.replace("{surname}", surname) \
			.replace("{given}", given) \
			.replace("{short}", given_short) \
			.replace("{given_short}", given_short) \
			.replace("{surname_short}", surname_short)
	return {
		"display": display,
		"culture": str(pack.culture),
		"culture_label": str(pack.get("label", pack.culture)),
		"surname": surname,
		"given": given,
		"call_sign": call_sign,
		"titles": titles,
	}

func _pick(arr: Array) -> Variant:
	if arr.is_empty():
		return ""
	return arr[rng.randi_range(0, arr.size() - 1)]