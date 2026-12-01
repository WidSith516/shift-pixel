extends RefCounted
## 口癖与语域：每个人说话的方式不是同一个模板换个名字。
##
## 用户要求：口语化程度与口癖应当**每个人都有差别**。
## 所以这里不是一句"话说得很轻"，而是可量化的三件事：
##   level   口语化程度（低/中/高）→ 影响提示词里"能不能带语气词"
##   max_len 一句最多几个字（耗竭的人说不出长句）
##   tics    口癖（3 个），提示词要求"至多用其中一个"，生成后可以查它在不在
## 数据在 data/dialogue/speech.json，按病类簇给一套，个人可覆写。

const PATH := "res://data/dialogue/speech.json"

static var _doc: Dictionary = {}
static var _loaded := false


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if parsed is Dictionary:
		_doc = parsed


## 诊断标签 → 簇。找不到就退回"回避"（最不冒犯的一种）。
static func cluster_of(actor: Dictionary) -> String:
	_load()
	var dx := str(actor.get("diagnosis", ""))
	var map: Dictionary = _doc.get("conditions", {})
	if map.has(dx):
		return str(map[dx])
	for k in map:
		if dx.find(str(k)) >= 0:
			return str(map[k])
	return "回避"


## 解析出这个人的说话方式：簇默认值 + 个人覆写。
static func resolve(actor: Dictionary) -> Dictionary:
	_load()
	var cluster := cluster_of(actor)
	var base: Dictionary = (_doc.get("clusters", {}) as Dictionary).get(cluster, {})
	if base.is_empty():
		base = {"level": "中", "max_len": 12, "tics": [], "fillers": [],
			"samples": [], "hate": ""}
	var out := {
		"cluster": cluster,
		"level": str(base.get("level", "中")),
		"max_len": int(base.get("max_len", 12)),
		"tics": (base.get("tics", []) as Array).duplicate(),
		"fillers": (base.get("fillers", []) as Array).duplicate(),
		"samples": (base.get("samples", []) as Array).duplicate(),
		"hate": str(base.get("hate", "")),
	}
	var over: Dictionary = (_doc.get("residents", {}) as Dictionary).get(
		str(actor.get("name", "")), {})
	if not over.is_empty():
		for k in over:
			out[str(k)] = over[k]
	return out


## 给提示词的一句话：口语化 + 句长上限 + 口癖
static func describe(style: Dictionary) -> String:
	var level := str(style.get("level", "中"))
	var span: String = str({"低": "几乎不带语气词，句子短，常说半句就停",
		"中": "正常说话，偶尔带一个语气词",
		"高": "话密，带语气词和重复，急起来会绕回去"}.get(level, "正常说话"))
	var tics: Array = style.get("tics", [])
	var tic_txt := ""
	if not tics.is_empty():
		tic_txt = "；口癖：%s（至多用其中一个）" % "、".join(tics)
	return "%s%s；一句不超过 %d 字" % [span, tic_txt, int(style.get("max_len", 12))]


## 生成后检查口癖：命中几个。用于统计"这个人听起来像不像他"。
static func tics_hit(style: Dictionary, text: String) -> int:
	var n := 0
	for t in (style.get("tics", []) as Array):
		if str(t) != "" and text.find(str(t)) >= 0:
			n += 1
	return n
