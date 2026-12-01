from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\resident_factory.gd")
src = p.read_text(encoding="utf-8")

old = '''	var defense_id := ""
	var defenses: Array = condition.get("defenses", [])
	if not defenses.is_empty():
		defense_id = str(defenses[rng.randi_range(0, defenses.size() - 1)])'''
new = '''	var defense_id := ""
	# v2 格式：defenses 是权重字典 {defense_id: weight}
	var defense_map = condition.get("defenses", {})
	if defense_map is Dictionary and not (defense_map as Dictionary).is_empty():
		defense_id = _weighted_defense(defense_map)
	elif defense_map is Array and not (defense_map as Array).is_empty():
		# 兼容 v1 格式
		defense_id = str((defense_map as Array)[rng.randi_range(0, (defense_map as Array).size() - 1)])'''
if old in src:
    src = src.replace(old, new, 1)
    print("factory fixed")
else:
    print("NOT FOUND")

# 加加权选择函数
if "_weighted_defense" not in src.split("func make_resident")[0]:
    src = src.rstrip() + '''

## 按权重从防御字典里选一个
func _weighted_defense(map: Dictionary) -> String:
	var total := 0.0
	for k in map:
		total += float(map[k])
	if total <= 0.0:
		return ""
	var roll := rng.randf() * total
	var cur := 0.0
	for k in map:
		cur += float(map[k])
		if roll <= cur:
			return str(k)
	return str(map.keys()[map.keys().size() - 1])
'''
    print("helper added")

p.write_text(src, encoding="utf-8")
print("done")
