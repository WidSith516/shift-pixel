import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_panel.gd")
s = p.read_text(encoding="utf-8")

# _refresh：把数据推给 shader 视图，而不是让 Control 重绘递归线
old = '''	_name_label.text = str(p.get("name", ""))
	_graph_holder.queue_redraw()
	_render_observation(p)
	_render_status(p)'''
new = '''	_name_label.text = str(p.get("name", ""))
	_push_fractal_profile(p)
	_render_observation(p)
	_render_status(p)'''
assert old in s
s = s.replace(old, new, 1)

# 追加：把一个人映射成 shader 规则参数，并给出节点标记
anchor = "func _current_to_graph() -> Dictionary:"
assert anchor in s
block = '''## 把一个人映射成分形规则参数。
## 每个 uniform 都有明确含义，不是"随手调个好看的数字"：
##   fragmentation —— 碎片化：防御机制越多、越分裂，扇区越多、枝越抖
##   occlusion     —— 遮挡：自我暴露越低，外侧越黑并出现割裂线
##   arousal       —— 唤起：愤怒+疲劳，控制亮度与呼吸速度
##   testimony     —— 证词密度：节点数（能点的地方）
##   seed          —— 每个人固定，保证同一个人的图形不随机跳变
func _push_fractal_profile(p: Dictionary) -> void:
	var defense: float = clampf(_def_intensity(p) / 1.5, 0.0, 1.0)
	var anger: float = clampf(float(p.get("anger", 20)) / 100.0, 0.0, 1.0)
	var fatigue: float = clampf(float(p.get("fatigue", 30)) / 100.0, 0.0, 1.0)
	var trust: float = clampf(float(p.get("trust", 50)) / 100.0, 0.0, 1.0)
	var solidarity: float = clampf(float(p.get("solidarity", 50)) / 100.0, 0.0, 1.0)
	var secrecy: float = 1.0 - clampf(float(p.get("openness", 0.6)), 0.0, 1.0)
	var testimony: float = clampf(float((p.get("history", []) as Array).size()) / 8.0 + 0.15, 0.0, 1.0)

	var profile := {
		"fragmentation": clampf(0.18 + defense * 0.55 + (1.0 - trust) * 0.25, 0.0, 1.0),
		"occlusion": clampf(secrecy * 0.7 + (1.0 - solidarity) * 0.3, 0.0, 1.0),
		"arousal": clampf(anger * 0.65 + fatigue * 0.35, 0.0, 1.0),
		"testimony": testimony,
		"seed": float(hash(str(p.get("id", "")))) % 997.0 / 997.0,
	}
	if _graph_holder != null and _graph_holder.has_method("apply_profile"):
		_graph_holder.apply_profile(profile)
	# 标记：中心 + 三个经验锚点（位置固定，只是给人一个可点的锚）
	if _graph_holder != null and _graph_holder.has_method("set_markers"):
		_graph_holder.set_markers([
			{"x": 0.5, "y": 0.5, "hot": true},
			{"x": 0.30, "y": 0.34, "hot": false},
			{"x": 0.70, "y": 0.38, "hot": false},
			{"x": 0.52, "y": 0.72, "hot": false},
		])

'''
s = s.replace(anchor, block + anchor, 1)
p.write_text(s, encoding="utf-8")
print("psyche_panel: profile mapping added")