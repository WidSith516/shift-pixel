import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\avatar_render.gd")
s = p.read_text(encoding="utf-8")

old = '''	builder.build(person.avatar)'''
new = '''	# 用骨骼方案出图，和捏人页一致；不同岗位给不同姿态，避免 8 张一个样。
	builder.build_rig(person.avatar, {
		"fatigue": int(person.get("fatigue", 0)),
		"wellness": int(person.get("wellness", 100)),
		"sick": bool(person.get("sick", false)),
		"injured": bool(person.get("injured", false)),
		"anger": int(person.get("anger", 20)),
		"build": 1.0,
	}, _pose_for(person), 0.030)'''
assert old in s
s = s.replace(old, new, 1)

s = s.rstrip() + '''


## 与捏人页同一套姿态映射
func _pose_for(p: Dictionary) -> String:
	var role := str(p.get("role", ""))
	match role:
		"maintenance", "engineer":
			return "reach"
		"quartermaster", "logistics":
			return "carry"
		"medic":
			return "lean"
		"keeper", "archivist":
			return "sit"
		_:
			return "idle"
'''
p.write_text(s, encoding="utf-8")
print("avatar_render: uses rig + pose")