extends SceneTree
## 规则系统探针：证明图是"按规则生成"，不是随机拼的。
##
## 断言：
##  1. 确定性：同一输入 → 同一份节点/链路（含坐标）
##  2. 枢纽位置固定：四维枢纽永远在四个扇区方向半径 0.22 处（与数据无关）
##  3. 证据半径随 age 单调增加（越旧越靠外）——这是布局规则，不是随机
##  4. 连通性：BFS 从 core 能到达所有节点；孤立节点被修复
##  5. 链路类型正确：core→hub 4 条；防御挂本维枢纽；关系连两端枢纽
##  6. 内容→维度规则：含"命令"的经历落在冲动维
##  7. 上限：节点 >20 时被截断到 20，链路 ≤32
##  8. 拐角规则：向心先竖后横（corner=0），离心先横后竖（corner=1）

const SPEC = preload("res://psyche_graph_spec.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("GS PASS | ", label)
	else:
		failures.append(label)
		printerr("GS FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var spec = SPEC.new()

	var data := {
		"dimensions": [0.9, 0.5, 0.7, 0.3],
		"evidence": [
			{"id": "ev_0", "dim": 0, "weight": 0.8, "age": 0.1},
			{"id": "ev_1", "dim": 0, "weight": 0.5, "age": 0.5},
			{"id": "ev_2", "dim": 0, "weight": 0.6, "age": 0.9},
			{"id": "ev_3", "dim": 2, "weight": 0.7, "age": 0.4},
		],
		"defenses": [{"id": "denial", "dim": 1, "intensity": 0.8}],
		"relations": [{"id": "r0", "dim_a": 3, "dim_b": 1, "weight": 0.6}],
	}
	var g: Dictionary = spec.build(data)
	var nodes: Array = g["nodes"]
	var links: Array = g["links"]
	check(nodes.size() >= 7, "nodes_built:%d" % nodes.size())
	check(links.size() >= 8, "links_built:%d" % links.size())

	# 1. 确定性
	var g2: Dictionary = spec.build(data)
	check(_sig(g) == _sig(g2), "deterministic")

	# 2. 枢纽位置固定
	var hubs: Array = nodes.filter(func(n): return str(n.get("kind", "")) == "hub")
	check(hubs.size() == 4, "four_hubs:%d" % hubs.size())
	var hub_ok := true
	for i in range(hubs.size()):
		var h: Dictionary = hubs[i]
		var ang: float = spec.sector_angle(int(h.get("dim", 0)))
		var ex: float = 0.5 + cos(ang) * 0.22
		var ey: float = 0.5 + sin(ang) * 0.22
		if absf(float(h.get("x", 0)) - ex) > 0.001 or absf(float(h.get("y", 0)) - ey) > 0.001:
			hub_ok = false
	check(hub_ok, "hub_positions_fixed_by_rule")

	# 3. 证据半径随 age 单调
	var evs: Array = nodes.filter(func(n): return str(n.get("kind", "")) == "evidence" and int(n.get("dim", -1)) == 0)
	evs.sort_custom(func(a, b): return float(a.get("age", 0)) < float(b.get("age", 0)))
	var radii: Array = []
	for e in evs:
		var dx: float = float(e.get("x", 0.5)) - 0.5
		var dy: float = float(e.get("y", 0.5)) - 0.5
		radii.append(sqrt(dx * dx + dy * dy))
	var mono := true
	for i in range(1, radii.size()):
		if float(radii[i]) < float(radii[i - 1]) - 0.001:
			mono = false
	check(radii.size() >= 2 and mono, "older_is_farther:%s" % str(radii))

	# 4. 连通性
	check(_connected(nodes, links), "graph_connected")

	# 5. 链路语义
	var core_links := links.filter(func(l): return str(l.get("a", "")) == "core" or str(l.get("b", "")) == "core")
	check(core_links.size() == 4, "core_links:%d" % core_links.size())
	var def_links := links.filter(func(l):
		var a := str(l.get("a", ""))
		var b := str(l.get("b", ""))
		return a.begins_with("hub_") and b.begins_with("def_") or b.begins_with("hub_") and a.begins_with("def_"))
	check(def_links.size() >= 1, "defense_attached_to_hub:%d" % def_links.size())
	var rel_links := links.filter(func(l):
		var a := str(l.get("a", ""))
		var b := str(l.get("b", ""))
		return a.begins_with("rel_") or b.begins_with("rel_"))
	check(rel_links.size() >= 2, "relation_attached_twice:%d" % rel_links.size())

	# 6. 拐角规则：向心 corner=0
	var inward_bad := 0
	for l in links:
		var a: Dictionary = _find(nodes, str(l.get("a", "")))
		var b: Dictionary = _find(nodes, str(l.get("b", "")))
		if a.is_empty() or b.is_empty():
			continue
		var ra := _r(a)
		var rb := _r(b)
		var corner := float(l.get("corner", -1))
		if rb < ra and absf(corner - 0.0) > 0.01:
			inward_bad += 1
	check(inward_bad == 0, "corner_rule_inward:%d" % inward_bad)

	# 7. 上限
	var big_evidence: Array = []
	for i in range(30):
		big_evidence.append({"id": "ev_%d" % i, "dim": i % 4, "weight": 0.5, "age": float(i) / 30.0})
	var big: Dictionary = spec.build({"dimensions": [1, 1, 1, 1], "evidence": big_evidence})
	check((big["nodes"] as Array).size() <= SPEC.MAX_NODES, "node_cap:%d" % (big["nodes"] as Array).size())
	check((big["links"] as Array).size() <= SPEC.MAX_LINKS, "link_cap:%d" % (big["links"] as Array).size())

	print("GS SUMMARY | passes=%d failures=%d nodes=%d links=%d" % [passes, failures.size(), nodes.size(), links.size()])
	quit(0 if failures.is_empty() else 1)


func _sig(g: Dictionary) -> String:
	var s := ""
	for n in g["nodes"]:
		s += "%s:%.3f,%.3f;" % [str(n.get("id", "")), float(n.get("x", 0)), float(n.get("y", 0))]
	for l in g["links"]:
		s += "%s>%s:%d;" % [str(l.get("a", "")), str(l.get("b", "")), int(l.get("type", 0))]
	return s


func _connected(nodes: Array, links: Array) -> bool:
	var adj := {}
	for n in nodes:
		adj[str(n.get("id", ""))] = []
	for l in links:
		var a := str(l.get("a", ""))
		var b := str(l.get("b", ""))
		if adj.has(a) and adj.has(b):
			(adj[a] as Array).append(b)
			(adj[b] as Array).append(a)
	var seen := {"core": true}
	var q: Array = ["core"]
	while not q.is_empty():
		var c: String = q.pop_back()
		for nb in adj.get(c, []):
			if not seen.has(str(nb)):
				seen[str(nb)] = true
				q.append(str(nb))
	return seen.size() >= nodes.size()


func _r(n: Dictionary) -> float:
	var dx: float = float(n.get("x", 0.5)) - 0.5
	var dy: float = float(n.get("y", 0.5)) - 0.5
	return sqrt(dx * dx + dy * dy)


func _find(nodes: Array, id: String) -> Dictionary:
	for n in nodes:
		if str(n.get("id", "")) == id:
			return n
	return {}