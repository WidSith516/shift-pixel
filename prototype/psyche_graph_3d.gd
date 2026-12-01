extends RefCounted
## 真实 3D 图谱布局：把精神数据摆成能在三维空间里看的东西。
##
## 与 psyche_graph_spec 的区别：
##   spec 输出的是"归一化平面坐标 + z 分层"，由 2D shader 假装三维；
##   这里输出的是**真实三维世界坐标**（Vector3，单位米），
##   交给 MultiMesh 立方体在 Camera3D 里渲染。
##
## 坐标约定：Y 向上，X 向右，Z 朝向观察者。原点在整组中心。
## 尺度：约 2.4 m 见方，相机在 (1.8, 1.5, 2.6) 看向原点。
##
## 布局规则（R 系列，与 2D 版同构但空间化）：
##   L1 核心悬在上方 (0, +0.75, 0)，是唯一"高处"的东西——被仰视。
##   L2 四维枢纽在水平面圆周上，半径 0.62，高度 0：
##      记忆(-X) / 防御(+X) / 冲动(+Z) / 关系(-Z)，方位固定不随机。
##   L3 证据从所属枢纽向外上方放射：距离 0.5–1.05，高度 0.05–0.55；
##      age 越大 → 越远越低（沉淀）。
##   L4 防御悬在枢纽外侧同一方位，高度 -0.45（下沉），
##      形成"心理上想往下埋"的读法。
##   L5 关系节点落在两枢纽之间的弦上，高度 +0.18。
##   L6 链路：core→hub 从上方垂落（有落差，读得出层级）；
##      hub→证据沿放射方向；hub→防御垂直下沉；关系连两端枢纽。
##
## 这样形成的空间结构：一个悬空的核，四条向下的枝，证据往上散，
## 防御往下沉 —— 从任何角度看都不是同心圆。

const SPEC_2D = preload("res://psyche_graph_spec.gd")

const CORE_POS := Vector3(0.0, 0.78, 0.0)
const HUB_RADIUS := 0.62
const HUB_Y := 0.0
const EVIDENCE_MIN_D := 0.48
const EVIDENCE_MAX_D := 1.06
const EVIDENCE_MIN_Y := 0.05
const EVIDENCE_MAX_Y := 0.55
const DEFENSE_Y := -0.46
const RELATION_Y := 0.18

## 尺寸整体放大（原值在 900px 视口里只有 3–5 px，几乎看不见）
const SIZE_CORE := 0.24
const SIZE_HUB := 0.15
const SIZE_EVIDENCE := 0.095
const SIZE_DEFENSE := 0.12
const SIZE_RELATION := 0.105

## 四维方位角（正视 XZ 平面，从 +X 起算）
func hub_angle(dim: int) -> float:
	# 记忆 -X(180°) 防御 +X(0°) 冲动 +Z(90°) 关系 -Z(270°)
	match dim:
		0: return PI
		1: return 0.0
		2: return PI * 0.5
		_: return PI * 1.5


func hub_pos(dim: int) -> Vector3:
	var a := hub_angle(dim)
	return Vector3(cos(a) * HUB_RADIUS, HUB_Y, sin(a) * HUB_RADIUS)


func _hash01(id: String, salt: float) -> float:
	return fposmod(float(absi(hash(id + str(salt)))), 1000.0) / 1000.0


## 主入口。data 同 psyche_graph_spec.build() 的输入。
## 返回 {nodes:[{id, kind, pos:Vector3, size, dim, weight, label}],
##        links:[{a, b, type, w}], stats:{...}}
func build(data: Dictionary) -> Dictionary:
	var dims: Array = data.get("dimensions", [0.5, 0.5, 0.5, 0.5])
	var evidence: Array = data.get("evidence", [])
	var defenses: Array = data.get("defenses", [])
	var relations: Array = data.get("relations", [])

	var nodes: Array = []
	var links: Array = []

	# L1 核心
	nodes.append({"id": "core", "kind": "core", "pos": CORE_POS, "size": SIZE_CORE,
		"dim": 0, "weight": 1.0, "label": "自我"})

	# L2 四维枢纽
	for d in range(4):
		var act: float = clampf(float(dims[d]) if d < dims.size() else 0.5, 0.08, 1.0)
		var p := hub_pos(d)
		nodes.append({"id": "hub_%d" % d, "kind": "hub", "pos": p,
			"size": SIZE_HUB * (0.82 + 0.42 * act), "dim": d, "weight": act,
			"label": ["记忆", "防御", "冲动", "关系"][d]})
		# L6 core→hub：从上方垂落
		links.append({"a": "core", "b": "hub_%d" % d, "type": d, "w": 0.5 + 0.5 * act})

	# L3 证据：按维分组，从枢纽向外上方放射
	var by_dim: Dictionary = {}
	for e in evidence:
		var d2: int = clampi(int((e as Dictionary).get("dim", 0)), 0, 3)
		if not by_dim.has(d2):
			by_dim[d2] = []
		by_dim[d2].append(e)
	for d3 in by_dim:
		var list: Array = by_dim[d3]
		list.sort_custom(func(a, b): return float((a as Dictionary).get("age", 0.5)) < float((b as Dictionary).get("age", 0.5)))
		var base := hub_angle(int(d3))
		for i in range(list.size()):
			var e2: Dictionary = list[i]
			var age: float = clampf(float(e2.get("age", 0.5)), 0.0, 1.0)
			var weight: float = clampf(float(e2.get("weight", 0.5)), 0.05, 1.0)
			var spread: float = deg_to_rad(64.0)
			var step: float = 0.0 if list.size() <= 1 else (float(i) / float(list.size() - 1) - 0.5)
			var ang: float = base + step * spread + (_hash01(str(e2.get("id", "e")), 3.0) - 0.5) * 0.18
			var dist: float = lerpf(EVIDENCE_MIN_D, EVIDENCE_MAX_D, age)
			var y: float = lerpf(EVIDENCE_MAX_Y, EVIDENCE_MIN_Y, age) + (_hash01(str(e2.get("id", "e")), 7.0) - 0.5) * 0.08
			var pos := Vector3(cos(ang) * dist, y, sin(ang) * dist)
			var nid := str(e2.get("id", "e%d" % i))
			nodes.append({"id": nid, "kind": "evidence", "pos": pos,
				"size": SIZE_EVIDENCE * (0.75 + 0.6 * weight), "dim": int(d3),
				"weight": weight, "age": age, "label": str(e2.get("label", ""))})
			links.append({"a": "hub_%d" % int(d3), "b": nid, "type": int(d3), "w": 0.3 + 0.5 * weight})

	# L4 防御：同方位外侧、下沉
	for df in defenses:
		var d4: int = clampi(int((df as Dictionary).get("dim", 1)), 0, 3)
		var inten: float = clampf(float((df as Dictionary).get("intensity", 0.5)), 0.05, 1.0)
		var ang2: float = hub_angle(d4) + (_hash01(str((df as Dictionary).get("id", "d")), 11.0) - 0.5) * 0.5
		var nid2 := "def_%s" % str((df as Dictionary).get("id", "d"))
		var pos2 := Vector3(cos(ang2) * (HUB_RADIUS + 0.34), DEFENSE_Y, sin(ang2) * (HUB_RADIUS + 0.34))
		nodes.append({"id": nid2, "kind": "defense", "pos": pos2,
			"size": SIZE_DEFENSE * (0.8 + 0.7 * inten), "dim": d4, "weight": inten,
			"label": str((df as Dictionary).get("label", ""))})
		links.append({"a": "hub_%d" % d4, "b": nid2, "type": d4, "w": 0.4 + 0.4 * inten})

	# L5 关系：两枢纽之间的弦上
	for r in relations:
		var da: int = clampi(int((r as Dictionary).get("dim_a", 3)), 0, 3)
		var db: int = clampi(int((r as Dictionary).get("dim_b", 3)), 0, 3)
		var w: float = clampf(float((r as Dictionary).get("weight", 0.5)), 0.05, 1.0)
		var pa := hub_pos(da)
		var pb := hub_pos(db)
		var nid3 := "rel_%s" % str((r as Dictionary).get("id", "r"))
		var mid := (pa + pb) * 0.5
		mid.y = RELATION_Y
		nodes.append({"id": nid3, "kind": "relation", "pos": mid,
			"size": SIZE_RELATION * (0.8 + 0.5 * w), "dim": db, "weight": w,
			"label": str((r as Dictionary).get("label", ""))})
		links.append({"a": "hub_%d" % da, "b": nid3, "type": da, "w": 0.3 + 0.3 * w})
		links.append({"a": nid3, "b": "hub_%d" % db, "type": db, "w": 0.3 + 0.3 * w})

	# 统计包围盒（相机用）
	var lo := Vector3(9, 9, 9)
	var hi := Vector3(-9, -9, -9)
	for n in nodes:
		var p3: Vector3 = (n as Dictionary).get("pos", Vector3.ZERO)
		var sz: float = float((n as Dictionary).get("size", 0.05))
		lo = Vector3(minf(lo.x, p3.x - sz), minf(lo.y, p3.y - sz), minf(lo.z, p3.z - sz))
		hi = Vector3(maxf(hi.x, p3.x + sz), maxf(hi.y, p3.y + sz), maxf(hi.z, p3.z + sz))

	return {
		"nodes": nodes,
		"links": links,
		"stats": {
			"nodes": nodes.size(), "links": links.size(),
			"bounds_lo": [lo.x, lo.y, lo.z], "bounds_hi": [hi.x, hi.y, hi.z],
			"dims": dims.duplicate(),
			"layout": "spatial-3d-v1",
		},
	}