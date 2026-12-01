import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_panel.gd")
s = p.read_text(encoding="utf-8")

old_start = s.index("## 把一个人映射成分形规则参数。")
old_end = s.index("func _current_to_graph() -> Dictionary:")
new = '''## 把一个人映射成"精神核"参数。
## 每个参数都有明确来源，不是随手调的数字：
##   nucleus —— 哪一类核占主导（记忆/防御/冲动/关系）
##   valence —— 情感方向：信任+团结 抬高，愤怒压低
##   arousal —— 唤起：愤怒+疲劳
##   region  —— 四区激活：[记忆, 防御, 冲动, 关系]
func _push_fractal_profile(p: Dictionary) -> void:
	var defense: float = clampf(_def_intensity(p) / 1.5, 0.0, 1.0)
	var anger: float = clampf(float(p.get("anger", 20)) / 100.0, 0.0, 1.0)
	var fatigue: float = clampf(float(p.get("fatigue", 30)) / 100.0, 0.0, 1.0)
	var trust: float = clampf(float(p.get("trust", 50)) / 100.0, 0.0, 1.0)
	var solidarity: float = clampf(float(p.get("solidarity", 50)) / 100.0, 0.0, 1.0)
	var memory: float = clampf(float((p.get("history", []) as Array).size()) / 8.0 + 0.12, 0.0, 1.0)

	var region := [memory, defense, anger, solidarity]
	# 主导区决定"核"的类型：谁激活最强，就是谁在生成图形
	var best := 0
	for i in range(1, 4):
		if float(region[i]) > float(region[best]):
			best = i

	var profile := {
		"nucleus": best,
		"valence": clampf((trust + solidarity) - anger * 1.2 - 0.5, -1.0, 1.0),
		"arousal": clampf(anger * 0.6 + fatigue * 0.4, 0.0, 1.0),
		"region": region,
		"seed": fposmod(float(absi(hash(str(p.get("id", ""))))), 997.0) / 997.0,
	}
	if _graph_holder != null and _graph_holder.has_method("apply_profile"):
		_graph_holder.apply_profile(profile)
	# 标记：核 + 四区主干端点（可点）
	if _graph_holder != null and _graph_holder.has_method("set_markers"):
		_graph_holder.set_markers([
			{"x": 0.5, "y": 0.5, "hot": true},
			{"x": 0.68, "y": 0.68, "hot": float(region[0]) > 0.6},
			{"x": 0.32, "y": 0.68, "hot": float(region[1]) > 0.6},
			{"x": 0.32, "y": 0.32, "hot": float(region[2]) > 0.6},
			{"x": 0.68, "y": 0.32, "hot": float(region[3]) > 0.6},
		])

'''
s = s[:old_start] + new + s[old_end:]
p.write_text(s, encoding="utf-8")
print("psyche_panel: nucleus mapping")