extends RefCounted
## 生成参数合成层：把「权重档案 ← 任务预设 ← 调用现场覆写」合成一组可下发参数。
##
## 为什么单独抽一层，而不是在调用处写死 temp：
##   · 采样参数是权重的函数。Qwen2.5 在 top_p 0.95 / temp 0.9 下会散成解释文，
##     HakuChat 在 top_p 0.7 下会哑成单字。换权重不换参数，等价于换车不换挡。
##   · 采样参数也是任务的函数。对话要 temp 0.7（要有反应），
##     世界事件只能陈述事实，给 0.45；重抽要更确定，给 0.55。
##   · 调用方偶尔要临时加压（对照实验、复现某个坏例），所以最后还有一层覆写。
##
## 兼容策略：**不认识的键原样透传**。旧版 llama-cli 没有 --min-p，
## 侧车会自己按 --help 探测能力并丢掉不支持的项；这里不提前砍，
## 否则换一个更新的运行时反而用不上新参数。

const PATH := "res://data/dialogue/gen_params.json"

## 内置兜底：data 文件缺失/损坏时仍然能生成，且行为与文件默认值一致。
const DEFAULT_DOC := {
	"profiles": {
		"qwen2": {"temp": 0.72, "top_p": 0.85, "top_k": 30, "min_p": 0.05,
			"repeat_penalty": 1.08, "max_tokens": 64},
		"haku": {"temp": 0.8, "top_p": 0.9, "top_k": 40, "min_p": 0.0,
			"repeat_penalty": 1.12, "max_tokens": 48},
		"generic": {"temp": 0.8, "top_p": 0.9, "top_k": 40, "min_p": 0.0,
			"repeat_penalty": 1.1, "max_tokens": 64},
	},
	"match": [["qwen", "qwen2"], ["hakuchat", "haku"], ["haku", "haku"],
		["llama", "generic"], ["*", "generic"]],
	"tasks": {
		"talk": {"temp": 0.7, "max_tokens": 48, "seed": 0},
		"retry": {"temp": 0.55, "max_tokens": 48, "seed": 0},
		"event": {"temp": 0.45, "max_tokens": 40, "seed": 0},
		"sweep": {"temp": 0.7, "max_tokens": 48, "seed": 0},
	},
	"limits": {
		"temp": [0.0, 1.5], "top_p": [0.0, 1.0], "top_k": [-1, 200],
		"min_p": [0.0, 1.0], "repeat_penalty": [1.0, 2.0],
		"max_tokens": [8, 256], "seed": [-1, 2147483647],
	},
}

## 会做区间夹取的数值键
const NUM_KEYS := ["temp", "top_p", "top_k", "min_p", "repeat_penalty",
	"max_tokens", "seed", "n_samples"]

static var _doc_cache: Dictionary = {}
static var _doc_loaded := false


static func doc() -> Dictionary:
	if not _doc_loaded:
		_doc_loaded = true
		if FileAccess.file_exists(PATH):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
			if parsed is Dictionary:
				var d: Dictionary = parsed
				_doc_cache = d
	if _doc_cache.is_empty():
		return DEFAULT_DOC
	return _doc_cache


## 权重名 → 档案族。只认名字里出现的关键字，认不出就用 generic。
static func family_of(model: String) -> String:
	var low := model.to_lower()
	var rows: Array = doc().get("match", DEFAULT_DOC["match"])
	for row in rows:
		var pair: Array = row
		if pair.size() < 2:
			continue
		var needle: String = str(pair[0])
		if needle == "*" or low.find(needle) >= 0:
			return str(pair[1])
	return "generic"


static func profile_of(model: String) -> Dictionary:
	var fam := family_of(model)
	var profiles: Dictionary = doc().get("profiles", DEFAULT_DOC["profiles"])
	var p = profiles.get(fam, profiles.get("generic", {}))
	if p is Dictionary:
		return (p as Dictionary).duplicate(true)
	return {}


## 三层合成：档案 ← 任务 ← 覆写。model 传空串时跳过档案层
## （游戏侧只描述任务，权重档案由侧车按实际加载的权重补上，避免两边各写一份而漂移）。
static func resolve(model: String, task: String, overrides: Dictionary = {}) -> Dictionary:
	var out: Dictionary = {}
	if model != "":
		out = profile_of(model)
	var tasks: Dictionary = doc().get("tasks", DEFAULT_DOC["tasks"])
	var t = tasks.get(task, {})
	if t is Dictionary:
		out.merge((t as Dictionary).duplicate(true), true)
	out.merge(overrides.duplicate(true), true)
	return clamp_all(out)


## 游戏侧下发用：只描述任务与覆写，不带权重档案。
static func payload(task: String, overrides: Dictionary = {}) -> Dictionary:
	return resolve("", task, overrides)


static func clamp_all(p: Dictionary) -> Dictionary:
	var limits: Dictionary = doc().get("limits", DEFAULT_DOC["limits"])
	for k in NUM_KEYS:
		if not p.has(k):
			continue
		var v := float(p[k])
		var lim = limits.get(k, null)
		if lim is Array and (lim as Array).size() >= 2:
			var lo := float((lim as Array)[0])
			var hi := float((lim as Array)[1])
			v = clampf(v, lo, hi)
		if k in ["top_k", "max_tokens", "seed", "n_samples"]:
			p[k] = int(round(v))
		else:
			p[k] = v
	return p


## 给界面/日志看的一行
static func describe(p: Dictionary) -> String:
	var bits: Array = []
	for k in ["temp", "top_p", "top_k", "min_p", "repeat_penalty"]:
		if not p.has(k):
			continue
		var v := float(p[k])
		var s := ("%.2f" % v) if k in ["temp", "top_p", "min_p", "repeat_penalty"] else str(int(v))
		if k == "min_p" and v <= 0.001:
			continue
		bits.append("%s %s" % [k, s])
	if p.has("max_tokens"):
		bits.append("n %d" % int(p["max_tokens"]))
	return " · ".join(bits)
