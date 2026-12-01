extends RefCounted
## 关系维度：把「关系」从一个 0–100 的标量拆成**可分别变化**的几维。
##
## 为什么必须拆（用户要求"数值化角色间的维度关系"）：
##   单一好感度会把"怕"和"亲"压成同一个数——被威胁两次和一起熬过一夜都写 55，
##   于是 NPC 只能用同一种态度回应两种完全相反的处境。
##
## 维度（都对"从 from 看向 to"这一个方向成立，存成 "from>to"）：
##   trust        信任：他会不会害我
##   closeness    亲近：我愿不愿意待在他旁边
##   debt         亏欠：我欠他的 / 他帮过我
##   fear         畏惧：我怕他
##   understanding 理解：我懂他到什么程度（内部量，不直接上屏）
##
## 全部 0–100。初始 50 表示"没有定论"，不是"中立好感"。

const DIMS := ["trust", "closeness", "debt", "fear", "understanding"]
const DIM_LABEL := {
	"trust": "信任", "closeness": "亲近", "debt": "亏欠",
	"fear": "畏惧", "understanding": "了解",
}
const YOU := "you"


static func blank() -> Dictionary:
	var d := {}
	for k in DIMS:
		d[k] = 50
	return d


static func key(from_id: String, to_id: String) -> String:
	return "%s>%s" % [from_id, to_id]


## 取某一方向的维度；不存在就建一份并写回 store（store 是 state.relations）
static func get_dims(store: Dictionary, from_id: String, to_id: String) -> Dictionary:
	var k := key(from_id, to_id)
	if not store.has(k):
		store[k] = blank()
	return store[k]


## 一次应对 → 各维增量。返回 {deltas, note}，不直接改 store（便于探针断言）。
## family: gentle / aggressive / deceive / defense / probe
static func deltas_for(family: String, verb: String) -> Dictionary:
	var d := {"trust": 0, "closeness": 0, "debt": 0, "fear": 0, "understanding": 0}
	var note := ""
	match family:
		"gentle":
			d.trust += 4
			d.closeness += 5
			d.fear -= 2
			if verb in ["倾听", "给台阶"]:
				d.understanding += 3
				note = "他没有被逼着说话"
			else:
				d.debt += 2
				note = "他记住了你给的好处"
		"forceful":
			d.fear += 7
			d.trust -= 5
			d.closeness -= 3
			if verb in ["威胁", "限时"]:
				d.fear += 3
				d.debt -= 2
				note = "他按你说的做了，但不是因为服你"
			else:
				note = "他退了一步，也记住了这一步"
		"deceive":
			# 骗成功时表面更好看，信任不升反降得慢——但欠的不是人情，是账
			d.trust += 1
			d.fear += 1
			d.understanding -= 1
			note = "他暂时信了"
		"defense":
			if verb in ["戳穿", "给合理化借口"]:
				d.understanding += 6
				d.closeness -= 2
				d.trust -= 3
				note = "他的说法被你自己说破了"
			else:
				d.closeness += 2
				d.understanding -= 1
				note = "他松了一口气"
		"probe":
			d.understanding += 3
			d.fear -= 1
			note = "你什么也没做，只看着"
		_:
			d.understanding += 1
			note = "一次没什么结果的接触"
	return {"deltas": d, "note": note}


## 把增量写回 store，返回写回后的维度（已 clamp）
static func apply(store: Dictionary, from_id: String, to_id: String, family: String,
		verb: String, weight: float = 1.0) -> Dictionary:
	var dims := get_dims(store, from_id, to_id)
	var calc := deltas_for(family, verb)
	var deltas: Dictionary = calc["deltas"]
	for k in DIMS:
		var delta := float(deltas.get(k, 0)) * weight
		if absf(delta) < 0.001:
			continue
		dims[k] = clampi(int(round(float(dims[k]) + delta)), 0, 100)
	store[key(from_id, to_id)] = dims
	return dims


## 提到一个在场的人：他对那人的「在意」与「了解」各涨一点，不改信任方向。
## 用的是很小的量（+1/+2），因为它只从"提起过"推出来，不足以改变判断。
static func apply_mention(store: Dictionary, from_id: String, to_id: String) -> Dictionary:
	if from_id == to_id:
		return {}
	var dims := get_dims(store, from_id, to_id)
	dims["closeness"] = clampi(int(dims.get("closeness", 50)) + 1, 0, 100)
	dims["understanding"] = clampi(int(dims.get("understanding", 50)) + 2, 0, 100)
	store[key(from_id, to_id)] = dims
	return dims


## 维度 → 一句"他怎么看你"。写得像观察，不像数值播报。
static func evaluate(dims: Dictionary) -> Dictionary:
	var t := int(dims.get("trust", 50))
	var c := int(dims.get("closeness", 50))
	var dbt := int(dims.get("debt", 50))
	var f := int(dims.get("fear", 50))
	var u := int(dims.get("understanding", 50))
	var label := "他对你还没有定论"
	var dominant := "trust"
	if f >= 60 and t < 40:
		label = "他躲着你"
		dominant = "fear"
	elif f >= 60:
		label = "他听你的，但不是因为信你"
		dominant = "fear"
	elif t >= 65 and c >= 60:
		label = "他把你算在自己人里"
		dominant = "closeness"
	elif dbt >= 65:
		label = "他觉得欠你的"
		dominant = "debt"
	elif t < 30:
		label = "他提防你"
		dominant = "trust"
	return {"label": label, "dominant": dominant, "scores": dims.duplicate(),
		"highest": _highest(dims)}


## 最高的一维（用于排序/取色，不用于上屏数值）
static func _highest(dims: Dictionary) -> String:
	var best := DIMS[0]
	var bv := -1
	for k in DIMS:
		var v := int(dims.get(k, 0))
		if v > bv:
			bv = v
			best = k
	return best


## 兼容旧调用：关系标量（0–100）→ 信任维，不让旧报告断掉
static func scalar_to_trust(v: int) -> int:
	return clampi(v, 0, 100)


## 面板用的行：每维一行，带中文名与当前值
static func rows(dims: Dictionary) -> Array:
	var out: Array = []
	for k in DIMS:
		out.append({"id": k, "label": str(DIM_LABEL.get(k, k)), "value": int(dims.get(k, 50))})
	return out
