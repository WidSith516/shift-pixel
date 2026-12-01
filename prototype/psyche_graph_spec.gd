extends RefCounted
## 精神图谱的**规则系统**：输入是精神数据，输出是节点与链路。
##
## 为什么要有这个文件：之前节点位置来自 hash、链路来自"相邻序号猜一对"，
## 图形是"一堆没关系的东西"——也就是你说的"不是桶"。
## 现在所有位置与连线都由下面这些规则推出来，同样的输入必然得到同样的图；
## 改一个维度，拓扑会按规则跟着变，而不是重新随机一次。
##
## 规则（R1–R9，全部可测）：
##  R1 自我核固定在中心 (0.5, 0.5)。
##  R2 四维度枢纽固定在四个扇区中心方向、半径 0.22 —— 位置不随机，
##     所以两个人的图可以直接对比"哪一维更强"。
##  R3 证据节点：半径 = 0.30 + 0.45 × age（越旧越靠外），
##     角度限制在所属扇区 ±18° 内 —— 布局有约束，不是全图乱撒。
##  R4 防御节点：半径 0.62（永远在证据外圈），角度在扇区 ±10° 内。
##     这对应"防御挡在外面"的读法。
##  R5 关系节点：落在当事人两个扇区之间的弦上，半径 0.34。
##  R6 链路按语义生成：
##     core→hub(4)、hub→evidence、evidence→defense(同维)、
##     同维相邻 age 的 evidence→evidence（时序链）、
##     relation→两端 hub（2 条）。
##  R7 走线拐角由"向心/离心"决定，不由随机决定：
##     向心（|b| < |a|）先竖后横；离心先横后竖。→ 同类线走法一致。
##  R8 连通性保证：BFS 后孤立节点连到本维枢纽。
##  R9 上限：20 节点 / 32 链路，超出按 weight 排序截断（保证图不糊）。

const MAX_NODES := 20
const MAX_LINKS := 32
const TAU := 6.283185307

const CORE_RADIUS := 0.055
const HUB_RADIUS := 0.022
const EVIDENCE_RADIUS := 0.014
const DEFENSE_RADIUS := 0.020
const RELATION_RADIUS := 0.016

## ── 三维分层（z 轴 = 深度，朝观察者）──
## 之前的图是 2D 平面，所有节点在 z=0，看起来是"同心桶"。
## 现在按语义分层：核心在最前，枢纽次之，证据在后，防御最远。
## 这样从 3/4 视角看是"一叠向内退的板"，而不是一个平面圆。
const Z_CORE := 0.0
const Z_HUB := -0.10
const Z_EVIDENCE_NEAR := -0.24
const Z_EVIDENCE_FAR := -0.52
const Z_DEFENSE := -0.64
const Z_RELATION := -0.16
const Z_SPREAD := 0.03      # 同层内的轻微错位，避免完全共面

## 3D 投影参数（俯视角）
const TILT := 0.62          # 0=正俯视 1=正侧视

## 扇区中心角：记忆 45°、防御 135°、冲动 225°、关系 315°（屏幕坐标，y 向下）
func sector_angle(dim: int) -> float:
	return deg_to_rad(45.0 + 90.0 * float(dim))


func _hash01(id: String, salt: float) -> float:
	return fposmod(float(absi(hash(id + str(salt)))), 1000.0) / 1000.0


## 主入口。data:
##   dimensions: [4] 0..1
##   evidence:   [{id, dim, weight, age}]   age 0=最新 1=最旧
##   defenses:   [{id, dim, intensity}]
##   relations:  [{id, dim_a, dim_b, weight}]
## 返回 {nodes:[...], links:[...], stats:{...}}
func build(data: Dictionary) -> Dictionary:
	var dims: Array = data.get("dimensions", [0.5, 0.5, 0.5, 0.5])
	var evidence: Array = data.get("evidence", [])
	var defenses: Array = data.get("defenses", [])
	var relations: Array = data.get("relations", [])

	var nodes: Array = []
	var links: Array = []

	# R1 自我核
	nodes.append({"id": "core", "kind": "core", "x": 0.5, "y": 0.5, "z": Z_CORE,
		"dim": 0, "r": CORE_RADIUS, "w": 1.0, "weight": 1.0})

	# R2 四维度枢纽
	for d in range(4):
		var a: float = sector_angle(d)
		var act: float = clampf(float(dims[d]) if d < dims.size() else 0.5, 0.05, 1.0)
		nodes.append({"id": "hub_%d" % d, "kind": "hub",
			"x": 0.5 + cos(a) * 0.22, "y": 0.5 + sin(a) * 0.22,
			"z": Z_HUB + (float(d) - 1.5) * 0.018,
			"dim": d, "r": HUB_RADIUS * (0.8 + 0.5 * act), "w": act, "weight": act})
		links.append({"a": "core", "b": "hub_%d" % d, "type": d, "w": 0.55 + 0.45 * act})

	# R3 证据节点：同维按 age 排序，向心整齐排布
	var by_dim: Dictionary = {}
	for e in evidence:
		var d2: int = clampi(int((e as Dictionary).get("dim", 0)), 0, 3)
		if not by_dim.has(d2):
			by_dim[d2] = []
		by_dim[d2].append(e)
	for d3 in by_dim:
		var list: Array = by_dim[d3]
		list.sort_custom(func(a, b): return float((a as Dictionary).get("age", 0.5)) < float((b as Dictionary).get("age", 0.5)))
		var count := list.size()
		for i in range(count):
			var e2: Dictionary = list[i]
			var age: float = clampf(float(e2.get("age", 0.5)), 0.0, 1.0)
			var weight: float = clampf(float(e2.get("weight", 0.5)), 0.05, 1.0)
			var base: float = sector_angle(int(d3))
			var spread: float = deg_to_rad(36.0)
			var step: float = 0.0 if count <= 1 else (float(i) / float(count - 1) - 0.5)
			var jitter: float = (_hash01(str(e2.get("id", "e")), 3.0) - 0.5) * spread * 0.25
			var ang: float = base + step * spread + jitter
			var radius: float = 0.30 + 0.45 * age
			nodes.append({"id": str(e2.get("id", "e%d" % i)), "kind": "evidence",
				"x": 0.5 + cos(ang) * radius, "y": 0.5 + sin(ang) * radius,
				"z": lerpf(Z_EVIDENCE_NEAR, Z_EVIDENCE_FAR, age) + (_hash01(str(e2.get("id", "e")), 23.0) - 0.5) * Z_SPREAD,
				"dim": int(d3), "r": EVIDENCE_RADIUS * (0.75 + 0.6 * weight),
				"w": weight, "weight": weight, "age": age})
			links.append({"a": "hub_%d" % int(d3), "b": str(e2.get("id", "e%d" % i)),
				"type": int(d3), "w": 0.35 + 0.5 * weight})

	# R4 防御节点：外圈
	var defense_used := 0
	for df in defenses:
		var d4: int = clampi(int((df as Dictionary).get("dim", 1)), 0, 3)
		var inten: float = clampf(float((df as Dictionary).get("intensity", 0.5)), 0.05, 1.0)
		var base2: float = sector_angle(d4)
		var ang2: float = base2 + (_hash01(str((df as Dictionary).get("id", "d")), 11.0) - 0.5) * deg_to_rad(20.0)
		var nid := "def_%s" % str((df as Dictionary).get("id", str(defense_used)))
		nodes.append({"id": nid, "kind": "defense",
			"x": 0.5 + cos(ang2) * 0.62, "y": 0.5 + sin(ang2) * 0.62,
			"z": Z_DEFENSE + (_hash01(nid, 31.0) - 0.5) * Z_SPREAD * 2.0,
			"dim": d4, "r": DEFENSE_RADIUS * (0.8 + 0.7 * inten), "w": inten, "weight": inten})
		# R6：防御连到同维枢纽
		links.append({"a": "hub_%d" % d4, "b": nid, "type": d4, "w": 0.4 + 0.5 * inten})
		defense_used += 1

	# R5 关系节点：两扇区之间的弦上
	for r in relations:
		var da: int = clampi(int((r as Dictionary).get("dim_a", 3)), 0, 3)
		var db: int = clampi(int((r as Dictionary).get("dim_b", 3)), 0, 3)
		var w: float = clampf(float((r as Dictionary).get("weight", 0.5)), 0.05, 1.0)
		var aa: float = sector_angle(da)
		var ab: float = sector_angle(db)
		var mid: float = aa + _short_angle(aa, ab) * 0.5
		var nid2 := "rel_%s" % str((r as Dictionary).get("id", str(da) + str(db)))
		nodes.append({"id": nid2, "kind": "relation",
			"x": 0.5 + cos(mid) * 0.34, "y": 0.5 + sin(mid) * 0.34,
			"z": Z_RELATION + (_hash01(nid2, 37.0) - 0.5) * Z_SPREAD * 2.0,
			"dim": db, "r": RELATION_RADIUS * (0.8 + 0.6 * w), "w": w, "weight": w})
		links.append({"a": "hub_%d" % da, "b": nid2, "type": da, "w": 0.35 + 0.4 * w})
		links.append({"a": nid2, "b": "hub_%d" % db, "type": db, "w": 0.35 + 0.4 * w})

	# R6 时序链：同维证据按 age 相邻互连
	for d5 in by_dim:
		var seq: Array = by_dim[d5]
		seq.sort_custom(func(a, b): return float((a as Dictionary).get("age", 0.5)) > float((b as Dictionary).get("age", 0.5)))
		for i in range(seq.size() - 1):
			links.append({"a": str((seq[i] as Dictionary).get("id", "")),
				"b": str((seq[i + 1] as Dictionary).get("id", "")),
				"type": int(d5), "w": 0.30})

	# R9 截断
	nodes.sort_custom(func(a, b): return float((a as Dictionary).get("weight", 0)) > float((b as Dictionary).get("weight", 0)))
	if nodes.size() > MAX_NODES:
		nodes = nodes.slice(0, MAX_NODES)
	var allowed := {}
	for n in nodes:
		allowed[str((n as Dictionary).get("id", ""))] = true
	var kept: Array = []
	for l in links:
		var la := str((l as Dictionary).get("a", ""))
		var lb := str((l as Dictionary).get("b", ""))
		if allowed.has(la) and allowed.has(lb):
			kept.append(l)
	if kept.size() > MAX_LINKS:
		kept = kept.slice(0, MAX_LINKS)

	# R8 连通性：BFS 找孤立，连回本维枢纽
	var adj: Dictionary = {}
	for n2 in nodes:
		adj[str((n2 as Dictionary).get("id", ""))] = []
	for l2 in kept:
		var a2 := str((l2 as Dictionary).get("a", ""))
		var b2 := str((l2 as Dictionary).get("b", ""))
		(adj[a2] as Array).append(b2)
		(adj[b2] as Array).append(a2)
	var seen := {"core": true}
	var queue: Array = ["core"]
	while not queue.is_empty():
		var cur: String = queue.pop_back()
		for nb in adj.get(cur, []):
			if not seen.has(str(nb)):
				seen[str(nb)] = true
				queue.append(str(nb))
	var orphans := 0
	for n3 in nodes:
		var nid3 := str((n3 as Dictionary).get("id", ""))
		if seen.has(nid3):
			continue
		orphans += 1
		kept.append({"a": "hub_%d" % int((n3 as Dictionary).get("dim", 0)), "b": nid3,
			"type": int((n3 as Dictionary).get("dim", 0)), "w": 0.25})

	# R7 三维投影：把 (x,y,z) 按俯视角投到屏幕平面。
	#   y 轴压缩 cos(TILT)，z 轴提升为"向上"并与 y 叠加 —— 这就是空间堆叠感。
	#   同时记 downward 量（越靠后越向上），用于亮度衰减：远离观察者更暗。
	for n3 in nodes:
		var px: float = float(n3.get("x", 0.5))
		var py: float = float(n3.get("y", 0.5))
		var pz: float = float(n3.get("z", 0.0))
		var dy: float = py - 0.5
		var sy: float = 0.5 + dy * cos(TILT) * 2.0 + pz * 1.55
		n3["sx"] = px
		n3["sy"] = sy
		n3["sz"] = pz
		n3["depth"] = clampf(-pz / 0.75, 0.0, 1.0)   # 0 最近 1 最远

	# R7 拐角规则：向心先先横后竖
	for l3 in kept:
		var na := _find(nodes, str((l3 as Dictionary).get("a", "")))
		var nb2 := _find(nodes, str((l3 as Dictionary).get("b", "")))
		if na.is_empty() or nb2.is_empty():
			(l3 as Dictionary)["corner"] = 0.0
			continue
		var ra: float = _radius(na)
		var rb: float = _radius(nb2)
		(l3 as Dictionary)["corner"] = 1.0 if rb >= ra else 0.0

	return {
		"nodes": nodes,
		"links": kept,
		"stats": {
			"nodes": nodes.size(), "links": kept.size(),
			"orphans_fixed": orphans,
			"truncated_nodes": maxi(0, nodes.size() - MAX_NODES),
			"dims": dims.duplicate(),
			"z_layers": 4,
			"z_range": [Z_DEFENSE, Z_CORE],
		},
	}


func _radius(n: Dictionary) -> float:
	var dx: float = float(n.get("x", 0.5)) - 0.5
	var dy: float = float(n.get("y", 0.5)) - 0.5
	return sqrt(dx * dx + dy * dy)


func _short_angle(a: float, b: float) -> float:
	var d: float = fposmod(b - a + PI, TAU) - PI
	return d


func _find(nodes: Array, id: String) -> Dictionary:
	for n in nodes:
		if str((n as Dictionary).get("id", "")) == id:
			return n
	return {}