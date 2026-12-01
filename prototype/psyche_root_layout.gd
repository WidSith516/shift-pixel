extends RefCounted
## 根系布局：从"根冠"向下生长，越深越细，证据挂在末端像根毛。
##
## 为什么改成根系：之前的"悬核 + 水平环"是示意图，不是有机结构。
## 真实根系有两个特征：
##   1. 主根向下（taproot），侧根从主根向外下方分叉，分级越深越细；
##   2. 根系密度随"需要供养的量"变化 —— 某个维度需要的多，那一支就粗。
## 这两点正好对上精神结构：
##   核心 = 根冠（一切从它长出）
##   六条主根 = decision_layer 的六个因素（防御/疾病/需求/边界/关系/制度）
##   侧根 = 证据按维度挂在对应主根末梢
##   根毛 = 关系（细而多，说明"底下的连接"）
##
## 同时把六因素的实际权重直接变成主干粗细 —— 这样"什么影响了 NPC 判断"
## 在图上一眼可见，不用读表。

const SPEC_2D = preload("res://psyche_graph_spec.gd")

## 根冠（起点）与生长方向
const CROWN_POS := Vector3(0.0, 1.15, 0.0)
const ROOT_SPREAD := 1.05        # 向下生长到底部的水平半径
const ROOT_DEPTH := 1.95         # 从根冠到底部的总深度

const SIZE_CROWN := 0.26
const SIZE_MAIN := 0.135
const SIZE_SIDE := 0.072
const SIZE_HAIR := 0.038
const SIZE_NODE := 0.062

## 六个决策因素 → 主根。角度按扇区均分，保证互不重叠。
const FACTORS := ["defence", "condition", "need", "boundary", "relation", "institution"]
const FACTOR_LABEL := {
	"defence": "防御", "condition": "疾病", "need": "需求",
	"boundary": "边界", "relation": "关系", "institution": "制度",
}

var factor_weights: Dictionary = {}   # 来自 decision_weights_v2.json


func set_weights(w: Dictionary) -> void:
	factor_weights = w.duplicate(true)


func factor_angle(i: int) -> float:
	# 六个方向均分；加一点固定偏移避免正对轴
	return float(i) * TAU() / 6.0 + 0.26


func TAU() -> float:
	return 6.283185307


func _hash01(id: String, salt: float) -> float:
	return fposmod(float(absi(hash(id + str(salt)))), 1000.0) / 1000.0


## 主根上某深度 t (0=根冠 1=底) 的中心点。
## 主根不是直线：沿深度有轻微摆动，越深越偏。
func main_root_point(i: int, t: float, weight: float) -> Vector3:
	var ang := factor_angle(i)
	var wob := sin(t * 3.4 + float(i) * 1.7) * 0.085 * t
	var spread := ROOT_SPREAD * (0.35 + 0.65 * t) * (0.6 + 0.5 * clampf(weight, 0.05, 1.0))
	var r := spread + wob
	var y := CROWN_POS.y - t * ROOT_DEPTH
	return Vector3(cos(ang) * r, y, sin(ang) * r)


## 侧根：从主根某点向外下方伸，深度越深侧根越短（真实根系特征）
func side_root_point(i: int, t0: float, u: float, side_sign: float) -> Vector3:
	var base := main_root_point(i, t0, 0.6)
	var ang := factor_angle(i) + side_sign * (0.55 + 0.25 * sin(t0 * 6.0 + float(i)))
	var length := (0.34 - 0.18 * t0) * (0.7 + 0.6 * _hash01(str(i), t0 * 13.0))
	var drop := length * 0.75
	return base + Vector3(cos(ang) * length * u, -drop * u, sin(ang) * length * u)


func build(data: Dictionary) -> Dictionary:
	var dims: Array = data.get("dimensions", [0.5, 0.5, 0.5, 0.5])
	var evidence: Array = data.get("evidence", [])
	var defenses: Array = data.get("defenses", [])
	var relations: Array = data.get("relations", [])
	var weights: Dictionary = data.get("factor_weights", factor_weights)

	var nodes: Array = []
	var links: Array = []

	# 根冠
	nodes.append({"id": "crown", "kind": "crown", "pos": CROWN_POS,
		"size": SIZE_CROWN, "dim": 0, "weight": 1.0, "label": "根冠"})

	# 六条主根：权重 → 粗细与长度
	var main_paths: Dictionary = {}
	for i in range(FACTORS.size()):
		var f: String = FACTORS[i]
		var w := clampf(float(weights.get(f, 0.16)), 0.02, 1.0)
		var steps := 7
		var prev_id := "crown"
		var path: Array = []
		for s in range(steps):
			var t := float(s + 1) / float(steps)
			var p := main_root_point(i, t, w)
			# 越深越细
			var sz := SIZE_MAIN * (1.0 - 0.62 * t) * (0.7 + 0.55 * w)
			var nid := "root_%s_%d" % [f, s]
			nodes.append({"id": nid, "kind": "main_root", "pos": p, "size": sz,
				"dim": i % 4, "weight": w, "factor": f, "depth": t,
				"label": FACTOR_LABEL[f] if s == 0 else ""})
			links.append({"a": prev_id, "b": nid, "type": i % 4, "w": 0.35 + 0.5 * w})
			prev_id = nid
			path.append(nid)
		main_paths[f] = path

	# 侧根：每条主根挂 3 条，越深越短
	for i in range(FACTORS.size()):
		var f: String = FACTORS[i]
		var w := clampf(float(weights.get(f, 0.16)), 0.05, 1.0)
		for k in range(3):
			var t0 := 0.28 + 0.24 * float(k)
			var side_sign := 1.0 if (k % 2 == 0) else -1.0
			var sid := "side_%s_%d" % [f, k]
			var sp := side_root_point(i, t0, 1.0, side_sign)
			nodes.append({"id": sid, "kind": "side_root", "pos": sp,
				"size": SIZE_SIDE * (0.8 + 0.4 * w), "dim": i % 4, "weight": w, "factor": f})
			# 挂到该深度最近的主根节点
			var host_idx := clampi(int(t0 * 7.0), 0, 6)
			links.append({"a": main_paths[f][host_idx], "b": sid, "type": i % 4, "w": 0.25 + 0.3 * w})

	# 证据：根毛，挂在主根末梢附近
	for e in evidence:
		var e2: Dictionary = e
		var dim := clampi(int(e2.get("dim", 0)), 0, 3)
		var fac: String = FACTORS[dim % FACTORS.size()]
		var age := clampf(float(e2.get("age", 0.5)), 0.0, 1.0)
		var weight := clampf(float(e2.get("weight", 0.5)), 0.05, 1.0)
		var path: Array = main_paths.get(fac, [])
		if path.is_empty():
			continue
		var host_i := clampi(int(age * float(path.size() - 1)), 0, path.size() - 1)
		var host_pos: Vector3 = Vector3.ZERO
		for n in nodes:
			if str((n as Dictionary).get("id", "")) == str(path[host_i]):
				host_pos = (n as Dictionary).get("pos", Vector3.ZERO)
				break
		var ang := _hash01(str(e2.get("id", "e")), 5.0) * TAU()
		var r := 0.16 + 0.20 * _hash01(str(e2.get("id", "e")), 9.0)
		var pos := host_pos + Vector3(cos(ang) * r, -0.05 - 0.10 * age, sin(ang) * r)
		nodes.append({"id": str(e2.get("id", "e")), "kind": "hair", "pos": pos,
			"size": SIZE_HAIR * (0.8 + 0.5 * weight), "dim": dim, "weight": weight,
			"label": str(e2.get("label", ""))})
		links.append({"a": str(path[host_i]), "b": str(e2.get("id", "e")),
			"type": dim, "w": 0.2 + 0.3 * weight})

	# 防御：深根处的结节（防御机制在深处形成硬块）
	for d in defenses:
		var d2: Dictionary = d
		var dim2 := clampi(int(d2.get("dim", 1)), 0, 3)
		var fac2: String = FACTORS[dim2 % FACTORS.size()]
		var inten := clampf(float(d2.get("intensity", 0.5)), 0.05, 1.0)
		var path2: Array = main_paths.get(fac2, [])
		if path2.is_empty():
			continue
		var deep_i := int(float(path2.size()) * 0.78)
		var host2: Vector3 = Vector3.ZERO
		for n in nodes:
			if str((n as Dictionary).get("id", "")) == str(path2[mini(deep_i, path2.size() - 1)]):
				host2 = (n as Dictionary).get("pos", Vector3.ZERO)
				break
		var nid2 := "nod_%s" % str(d2.get("id", "d"))
		nodes.append({"id": nid2, "kind": "nodule", "pos": host2 + Vector3(0, -0.06, 0),
			"size": SIZE_NODE * (0.9 + 0.8 * inten), "dim": dim2, "weight": inten,
			"label": str(d2.get("label", ""))})
		links.append({"a": str(path2[mini(deep_i, path2.size() - 1)]), "b": nid2,
			"type": dim2, "w": 0.4 + 0.4 * inten})

	# 关系：横向的根毛线（连接两条主根 —— 说明"两个人之间的连接"）
	for r2 in relations:
		var rr: Dictionary = r2
		var da: int = clampi(int(rr.get("dim_a", 0)), 0, 5) % FACTORS.size()
		var db: int = clampi(int(rr.get("dim_b", 2)), 0, 5) % FACTORS.size()
		var w2 := clampf(float(rr.get("weight", 0.5)), 0.05, 1.0)
		var t := 0.55 + 0.2 * _hash01(str(rr.get("id", "r")), 3.0)
		var pa := main_root_point(da, t, 0.5)
		var pb := main_root_point(db, t, 0.5)
		var mid := (pa + pb) * 0.5
		mid.y -= 0.12
		var nid3 := "rel_%s" % str(rr.get("id", "r"))
		nodes.append({"id": nid3, "kind": "relation", "pos": mid,
			"size": SIZE_SIDE * (0.9 + 0.4 * w2), "dim": db % 4, "weight": w2,
			"label": str(rr.get("label", ""))})
		links.append({"a": str(main_paths[FACTORS[da]][mini(int(t * 7), 6)]),
			"b": nid3, "type": da % 4, "w": 0.25 + 0.3 * w2})
		links.append({"a": nid3,
			"b": str(main_paths[FACTORS[db]][mini(int(t * 7), 6)]),
			"type": db % 4, "w": 0.25 + 0.3 * w2})

	# 包围盒
	var lo := Vector3(9, 9, 9)
	var hi := Vector3(-9, -9, -9)
	for n in nodes:
		var p3: Vector3 = (n as Dictionary).get("pos", Vector3.ZERO)
		var sz: float = float((n as Dictionary).get("size", 0.05))
		lo = Vector3(minf(lo.x, p3.x - sz), minf(lo.y, p3.y - sz), minf(lo.z, p3.z - sz))
		hi = Vector3(maxf(hi.x, p3.x + sz), maxf(hi.y, p3.y + sz), maxf(hi.z, p3.z + sz))

	return {"nodes": nodes, "links": links,
		"stats": {"nodes": nodes.size(), "links": links.size(),
			"bounds_lo": [lo.x, lo.y, lo.z], "bounds_hi": [hi.x, hi.y, hi.z],
			"layout": "root-system-v1", "factors": FACTORS.duplicate(),
			"weights": weights.duplicate()}}