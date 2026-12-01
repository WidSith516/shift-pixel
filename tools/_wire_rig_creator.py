import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\voxel_avatar.gd")
s = p.read_text(encoding="utf-8")

# 1) 引入形体与骨骼模块
old = 'const BODY = preload("res://voxel_body.gd")'
new = ('const BODY = preload("res://voxel_body.gd")\n'
       'const SHAPE = preload("res://body_shape.gd")\n'
       'const RIG = preload("res://voxel_rig.gd")')
assert old in s
s = s.replace(old, new, 1)

# 2) rig 成员
old2 = 'var signature: String = ""'
new2 = ('var signature: String = ""\n'
        '## 骨骼实例（build_rig 后有效）。它自己管动作，本节点只负责每帧驱动。\n'
        'var rig = null')
assert old2 in s
s = s.replace(old2, new2, 1)

# 3) build_rig：用 body_shape + voxel_rig 建"有比例的人"
old3 = 'func _build_legs(avatar: Dictionary, foot_y: float, leg_h: float) -> void:'
new3 = '''## 用解剖比例 + 骨骼重建角色。
## 与 build() 的区别：build() 是"部件盒"，出来仍偏方条；
## build_rig() 走 body_shape 的截面轮廓，并有真实骨节可以动。
func build_rig(avatar: Dictionary, body_state: Dictionary = {}, state: String = "idle", cell: float = 0.035) -> void:
	if _parts_root == null:
		_ready()
	for child in _parts_root.get_children():
		child.queue_free()
	body = body_state if body_state is Dictionary else {}
	face_style = str(avatar.get("face_style", FACE_DEFAULT))
	detail = "rig"
	cell_size = cell
	var palette := {
		"skin": _skin(avatar),
		"cloth": _cloth_color(avatar),
		"trouser": _cloth_color(avatar).darkened(0.28),
		"shoe": PALETTE.belt.darkened(0.30),
		"hair": _hair_color(avatar),
		"gauze": PALETTE.gauze,
	}
	var parts: Array = SHAPE.build_person(avatar, body, palette)
	rig = RIG.new()
	rig.build(_parts_root, parts, cell)
	rig.set_state(state)
	rig.animate(0.0)
	last_stats = rig.last_bone_stats.duplicate()
	last_stats["detail"] = "rig"
	last_stats["distinct_colors"] = 0
	signature = "%d|%d" % [int(last_stats.get("cells", 0)), parts.size()]

func _process(delta: float) -> void:
	if rig != null:
		rig.animate(delta)

func _build_legs(avatar: Dictionary, foot_y: float, leg_h: float) -> void:'''
assert old3 in s
s = s.replace(old3, new3, 1)

p.write_text(s, encoding="utf-8")
print("voxel_avatar: build_rig added")

# 4) creator 改用 build_rig
p2 = pathlib.Path(r"D:\shift-pixel\prototype\resident_creator.gd")
s2 = p2.read_text(encoding="utf-8")
old4 = '''	_avatar_builder.build(p.avatar, "closeup", {
		"fatigue": int(p.get("fatigue", 0)),
		"wellness": int(p.get("wellness", 100)),
		"sick": bool(p.get("sick", false)),
		"injured": bool(p.get("injured", false)),
		"anger": int(p.get("anger", 20)),
	})'''
new4 = '''	_avatar_builder.build_rig(p.avatar, {
		"fatigue": int(p.get("fatigue", 0)),
		"wellness": int(p.get("wellness", 100)),
		"sick": bool(p.get("sick", false)),
		"injured": bool(p.get("injured", false)),
		"anger": int(p.get("anger", 20)),
		"build": 1.0,
	}, _pose_for(p), 0.032)'''
assert old4 in s2, "creator rig block not found"
s2 = s2.replace(old4, new4, 1)

# 5) 姿态选择：按岗位给一个初始动作，避免 8 个人一个姿势
s2 = s2.rstrip() + '''


## 预览姿态：按岗位挑一个能看出"这人在干什么"的姿势。
## 不做成随机——否则同一个角色每次打开都不一样，没法比较。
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
p2.write_text(s2, encoding="utf-8")
print("resident_creator: rig + pose per role")