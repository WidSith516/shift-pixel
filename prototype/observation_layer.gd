extends RefCounted
## 观察与隐藏层：精神状态与部分行为初期不显示。
##
## 设计依据（用户确认）：
##  - 初期只显示出勤与完成
##  - 异常行为累积到阈值才出现可观察描述
##  - 诊断词永不显示
##
## 规则：
##   第 1 层（默认）：只显示出勤（来没来）、完成（干完没）、时长
##   第 2 层：同一异常累积 >= 3 次，才出现一句可观察描述（不带病因）
##   第 3 层：累积 >= 8 次，描述更多，仍不带病因
##   诊断词：任何层都不出现

const THRESHOLD_OBSERVE := 3
const THRESHOLD_DETAIL := 8

## 记录一次行为偏差。reason 是内部原因（不显示），observable 是可观察描述。
static func note_incident(person: Dictionary, kind: String, observable: String) -> void:
	if not person.has("incidents"):
		person["incidents"] = {}
	var bucket: Dictionary = person.incidents
	if not bucket.has(kind):
		bucket[kind] = {"count": 0, "observable": observable, "first_turn": 0}
	bucket[kind]["count"] = int(bucket[kind]["count"]) + 1

## 这个人现在能看到什么
static func visible_signals(person: Dictionary) -> Dictionary:
	var attendance := {
		"showed_up": not bool(person.get("dead", false)),
		"completed": int(person.get("completed", 0)),
		"last_action": str(person.get("last_action", "未入班")),
	}
	var observations: Array = []
	var details: Array = []
	var bucket: Dictionary = person.get("incidents", {})
	for kind in bucket:
		var entry: Dictionary = bucket[kind]
		var n := int(entry.get("count", 0))
		if n >= THRESHOLD_DETAIL:
			details.append(str(entry.get("observable", "")))
		elif n >= THRESHOLD_OBSERVE:
			observations.append(str(entry.get("observable", "")))
	return {
		"attendance": attendance,
		"observations": observations,
		"details": details,
		"layer": 3 if not details.is_empty() else (2 if not observations.is_empty() else 1),
	}

## 严格过滤：把一段文本里可能出现的诊断词替换掉
const FORBIDDEN := [
	"抑郁", "焦虑", "创伤后应激", "PTSD", "解离", "人格解体", "强迫",
	"边缘性", "障碍", "诊断", "症状", "病态", "精神病", "心理疾病",
	"躯体化", "转换症状", "情感麻木", "闪回", "侵入性",
]

static func sanitize(text: String) -> String:
	var out := text
	for word in FORBIDDEN:
		out = out.replace(word, "…")
	return out

static func contains_diagnosis(text: String) -> bool:
	for word in FORBIDDEN:
		if text.contains(word):
			return true
	return false