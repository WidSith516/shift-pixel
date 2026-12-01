extends RefCounted
## 发言人系统：同一件事的多个说法并存，界面上并排显示，不合并、不裁决。
##
## 设计依据（用户已确认）：
##  - 每条文本注名发言人
##  - 多人多说法并存
##  - 同一件事两套词并排可对照（institution / lived）
##
## 关键原则：这个系统不做「哪个说法才对」的判断。它只保证：
##   1) 每个说法都有署名
##   2) 相反的说法能同时存在
##   3) 玩家看到的是并排，不是被合并后的「客观版本」

const VOICE_PATH := "res://data/voice/pairs.json"
const ORDERS_PATH := "res://data/voice/orders.json"

var pairs: Dictionary = {}
var speakers: Dictionary = {}
var orders: Array = []
var phase_labels: Dictionary = {}

func setup() -> void:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(VOICE_PATH))
	if not parsed is Dictionary:
		return
	speakers = parsed.get("speakers", {})
	for entry in parsed.get("pairs", []):
		pairs[str(entry.get("id", ""))] = entry
	_load_orders()

func _load_orders() -> void:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(ORDERS_PATH))
	if not parsed is Dictionary:
		return
	orders = parsed.get("shifts", [])
	phase_labels = parsed.get("phase_labels", {})

## 取某一段的多份来源（不是一段权威叙述）
func sources_for_shift(shift: int) -> Array:
	for entry in orders:
		if int(entry.get("shift", -1)) == shift:
			return (entry.get("sources", []) as Array).duplicate(true)
	return []

## 某一段的主题 pair id
func pair_for_shift(shift: int) -> String:
	for entry in orders:
		if int(entry.get("shift", -1)) == shift:
			return str(entry.get("pair_id", ""))
	return ""

## 阶段名按发言人分开：同一状态在不同人嘴里不一样
func phase_label(phase: String, speaker: String = "institution") -> String:
	var entry: Dictionary = phase_labels.get(phase, {})
	return str(entry.get(speaker, entry.get("institution", phase)))

func has_pair(pair_id: String) -> bool:
	return pairs.has(pair_id)

## 取一对说法（并排用）
func get_pair(pair_id: String) -> Dictionary:
	var entry: Dictionary = pairs.get(pair_id, {})
	if entry.is_empty():
		return {}
	return {
		"id": pair_id,
		"fact": str(entry.get("fact", "")),
		"institution": entry.get("institution", {}).duplicate(),
		"lived": entry.get("lived", {}).duplicate(),
		"note": str(entry.get("note", "")),
	}

## 只取某一侧（用于需要单句的场合）
func line_for(pair_id: String, side: String) -> String:
	var entry: Dictionary = pairs.get(pair_id, {})
	if entry.is_empty():
		return ""
	var block: Dictionary = entry.get(side, {})
	return str(block.get("line", ""))

func term_for(pair_id: String, side: String) -> String:
	var entry: Dictionary = pairs.get(pair_id, {})
	if entry.is_empty():
		return ""
	var block: Dictionary = entry.get(side, {})
	return str(block.get("term", ""))

## 并排渲染成 RichTextLabel 用的 BBCode
func render_pair(pair_id: String, compact: bool = false) -> String:
	var p := get_pair(pair_id)
	if p.is_empty():
		return ""
	var inst: Dictionary = p.institution
	var lived: Dictionary = p.lived
	var lines: Array = []
	if not compact:
		lines.append("[color=#7f9390]%s[/color]" % str(p.fact))
		lines.append("")
	lines.append("[color=#d9b983]%s[/color]" % str(inst.get("term", "")))
	lines.append("[color=#c8bfa8]%s[/color]" % str(inst.get("line", "")))
	lines.append("")
	lines.append("[color=#a4c6a8]%s[/color]" % str(lived.get("term", "")))
	lines.append("[color=#d6ddd2]%s[/color]" % str(lived.get("line", "")))
	if not compact and str(p.note) != "":
		lines.append("")
		lines.append("[i][color=#7f9390]%s[/color][/i]" % str(p.note))
	return "\n".join(lines)

## 把一条普通报告升级为「带署名的说法」
## 返回 {speaker_id, speaker_display, text, limits, pair_id}
func attribute(text: String, speaker_kind: String, pair_id: String = "") -> Dictionary:
	var sp: Dictionary = speakers.get(speaker_kind, {})
	return {
		"speaker_kind": speaker_kind,
		"speaker_display": str(sp.get("display", speaker_kind)),
		"text": text,
		"tone": str(sp.get("tone", "")),
		"limits": str(sp.get("limits", "")),
		"pair_id": pair_id,
	}

## 所有 pair 的 id 列表，供 UI 枚举
func pair_ids() -> Array:
	var out: Array = pairs.keys()
	out.sort()
	return out

func speaker_kinds() -> Array:
	var out: Array = speakers.keys()
	out.sort()
	return out