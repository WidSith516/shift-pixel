import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_panel.gd")
s = p.read_text(encoding="utf-8")

# 用规则系统替换"直接推 profile"
start = s.index("## 把一个人映射成\"精神核\"参数。")
end = s.index("func _current_to_graph() -> Dictionary:")
new = '''## 把一个人映射成图数据，交给规则系统（psyche_graph_spec）生成节点与链路。
## 这里只负责"取数据"，不负责"摆位置"——位置与连线全是规则算的。
func _push_fractal_profile(p: Dictionary) -> void:
	var defense: float = clampf(_def_intensity(p) / 1.5, 0.0, 1.0)
	var anger: float = clampf(float(p.get("anger", 20)) / 100.0, 0.0, 1.0)
	var fatigue: float = clampf(float(p.get("fatigue", 30)) / 100.0, 0.0, 1.0)
	var trust: float = clampf(float(p.get("trust", 50)) / 100.0, 0.0, 1.0)
	var solidarity: float = clampf(float(p.get("solidarity", 50)) / 100.0, 0.0, 1.0)
	var history: Array = p.get("history", [])
	var memory: float = clampf(float(history.size()) / 8.0 + 0.10, 0.0, 1.0)

	# 证据：每条经历 → 一个节点。维度按经历内容/序号分配（可解释，不随机）
	var evidence: Array = []
	for i in range(history.size()):
		var item = history[i]
		var dim := i % 4
		var text := ""
		if item is Dictionary:
			text = str((item as Dictionary).get("text", (item as Dictionary).get("note", "")))
		else:
			text = str(item)
		# 关键词决定维度：这是"内容 → 结构"的规则，而不是序号随便分
		if text.find("命令") >= 0 or text.find("强制") >= 0:
			dim = 2
		elif text.find("拒绝") >= 0 or text.find("隐瞒") >= 0:
			dim = 1
		elif text.find("互助") >= 0 or text.find("一起") >= 0:
			dim = 3
		elif text.find("记得") >= 0 or text.find("以前") >= 0:
			dim = 0
		evidence.append({"id": "ev_%d" % i, "dim": dim,
			"weight": clampf(0.4 + 0.1 * float(i % 4), 0.1, 1.0),
			"age": clampf(float(history.size() - i) / maxf(1.0, float(history.size())), 0.0, 1.0)})

	# 防御：每个激活的防御机制 → 一个外圈节点
	var defenses: Array = []
	var st: Dictionary = p.get("defense_state", {})
	var active: Dictionary = st.get("active", {})
	for did in active:
		var inten: float = clampf(float((active[did] as Dictionary).get("intensity", 0.4)), 0.05, 1.0)
		var ddim: int = absi(hash(str(did))) % 4
		defenses.append({"id": str(did), "dim": ddim, "intensity": inten})

	# 关系：已知连向他人 → 扇区之间的弦节点
	var relations: Array = []
	var links: Array = p.get("known_links", [])
	for i in range(mini(links.size(), 3)):
		relations.append({"id": "lnk_%d" % i, "dim_a": 3, "dim_b": (i + 1) % 4,
			"weight": clampf(0.5 + 0.1 * float(i), 0.1, 1.0)})

	var data := {
		"dimensions": [memory, defense, anger, solidarity],
		"evidence": evidence,
		"defenses": defenses,
		"relations": relations,
	}
	var spec: Dictionary = GRAPHSPEC.new().build(data)
	if _graph_holder != null and _graph_holder.has_method("apply_graph"):
		_graph_holder.apply_graph(spec)
	# 低频微调：唤起影响流光速度（图形结构不变）
	if _graph_holder != null and "arousal_hint" in _graph_holder:
		_graph_holder.arousal_hint = clampf(anger * 0.6 + fatigue * 0.4, 0.0, 1.0)

	# 标记：核 + 四维枢纽（都在规则确定的固定位置）
	if _graph_holder != null and _graph_holder.has_method("set_markers"):
		var marks: Array = [{"x": 0.5, "y": 0.5, "hot": true}]
		for d in range(4):
			var ang: float = deg_to_rad(45.0 + 90.0 * float(d))
			marks.append({"x": 0.5 + cos(ang) * 0.22, "y": 0.5 + sin(ang) * 0.22,
				"hot": float(data["dimensions"][d]) > 0.6})
		_graph_holder.set_markers(marks)

'''
s = s[:start] + new + s[end:]

# 引入规则系统
if "const GRAPHSPEC" not in s:
    idx = s.index("const ")
    s = s[:idx] + 'const GRAPHSPEC = preload("res://psyche_graph_spec.gd")\n' + s[idx:]

p.write_text(s, encoding="utf-8")
print("psyche_panel: rule-based graph generation")