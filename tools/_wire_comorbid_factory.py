import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\resident_factory.gd")
s = p.read_text(encoding="utf-8")

# ── 1. 引入共病 ──
old = '''	var defense: Dictionary = (psyche.get("defenses", {}) as Dictionary).get(defense_id, {})'''
new = '''	var defense: Dictionary = (psyche.get("defenses", {}) as Dictionary).get(defense_id, {})

	# ── 共病：约 55% 的角色带第二种障碍 ──
	# 之前 comorbidity.gd 只有探针在调，生成的人物永远只有一种障碍，
	# 「两种障碍互相加剧」这条设计从未在角色身上发生过。
	var comorbid: Dictionary = {}
	if rng.randf() < 0.55:
		var hub = preload("res://world_systems.gd")
		comorbid = hub.comorbid_profile(world_seed + index * 104729, str(condition.get("id", "")))
	if not bool(comorbid.get("ok", false)):
		comorbid = {}
	var observable_list: Array = (condition.get("observable", []) as Array).duplicate()
	if not comorbid.is_empty():
		# 主障碍表现全保留，次障碍只取一部分：否则一个人会显得「什么都有」
		var merged: Array = comorbid.get("observable", [])
		for line in merged:
			if observable_list.size() >= 5:
				break
			if not observable_list.has(line):
				observable_list.append(line)'''
assert old in s
s = s.replace(old, new, 1)

# ── 2. psyche 里写入共病字段 ──
old2 = '''			"known_level": 0,
			"diagnosis_hidden": true,
		},'''
new2 = '''			"known_level": 0,
			"diagnosis_hidden": true,
			# 共病：combo 为空表示单一障碍；不为空时界面要显示「两种表现叠加」
			"comorbid": comorbid.get("combo", []),
			"comorbid_ok": not comorbid.is_empty(),
			"comorbid_dynamics": comorbid.get("dynamics", {}),
			"comorbid_describe": comorbid.get("describe", {}),
			"observable_all": observable_list,
		},'''
assert old2 in s
s = s.replace(old2, new2, 1)

# ── 3. observable 用合并后的列表 ──
old3 = '''			"observable": (condition.get("observable", []) as Array).duplicate(),'''
new3 = '''			"observable": observable_list,'''
assert old3 in s
s = s.replace(old3, new3, 1)

p.write_text(s, encoding="utf-8")
print("resident_factory patched")