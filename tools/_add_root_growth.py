import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_root_view.gd")
s = p.read_text(encoding="utf-8")

# 1) 生长参数
old = "var _cached_mat: ShaderMaterial = null"
new = '''var _cached_mat: ShaderMaterial = null

## 生长：0 → 1。按"离根冠的距离"推，远处先不出现（像根往下扎）。
var grow_amount := 1.0
var _grow_target := 1.0
var _grow_dist_ref := 3.0'''
assert old in s
s = s.replace(old, new, 1)

# 2) set_growth
if "func set_growth(" not in s:
    s = s.rstrip() + '''


## 从 0 长到 1。dist_ref 由 _frame_camera 估算的最大距离。
func set_growth(v: float) -> void:
	_grow_target = clampf(v, 0.0, 1.0)
	_apply_growth()


func _apply_growth() -> void:
	if cube_root == null:
		return
	grow_amount = clampf(grow_amount, 0.0, 1.0)
	# 每个节点按"与根冠的距离 / 参考距离"决定出现阈值
	for id in node_nodes:
		var mmi: MultiMeshInstance3D = node_nodes[id]
		if mmi.multimesh == null or mmi.multimesh.instance_count == 0:
			continue
		var base: Vector3 = mmi.get_meta("base_pos", Vector3.ZERO)
		var size: float = float(mmi.get_meta("size", 0.06))
		var d := base.distance_to(CROWN_AT)
		var thr := clampf(d / maxf(_grow_dist_ref, 0.001), 0.0, 0.95)
		var local := clampf((grow_amount - thr) / maxf(1.0 - thr, 0.02), 0.0, 1.0)
		var s2 := size * (0.10 + 0.90 * local)
		mmi.visible = local > 0.02
		mmi.multimesh.set_instance_transform(0, Transform3D(
			Basis.IDENTITY.scaled(Vector3(s2, s2, s2)), base))
	# 链路按两端平均距离决定
	for entry in link_entries:
		var mmi2: MultiMeshInstance3D = entry["mmi"]
		var pa: Vector3 = entry["a"]
		var pb: Vector3 = entry["b"]
		var cs: float = entry["cube"]
		var pts: Array = entry["points"]
		var thr2 := clampf(((pa.distance_to(CROWN_AT) + pb.distance_to(CROWN_AT)) * 0.5)
			/ maxf(_grow_dist_ref, 0.001), 0.0, 0.95)
		var local2 := clampf((grow_amount - thr2) / maxf(1.0 - thr2, 0.02), 0.0, 1.0)
		var n := int(round(float(pts.size()) * local2))
		mmi2.visible = n > 0
		mmi2.multimesh.instance_count = maxi(1, mini(n, pts.size()))
		if n > 0:
			var basis := Basis.IDENTITY.scaled(Vector3(cs, cs, cs))
			for i in range(mini(n, pts.size())):
				mmi2.multimesh.set_instance_transform(i, Transform3D(basis, pts[i]))
'''
    print("set_growth added")

# 3) 常量与成员
if "const CROWN_AT" not in s:
    s = s.replace("const LINK_CUBE := 0.030",
                  "const LINK_CUBE := 0.030\nconst CROWN_AT := Vector3(0.0, 1.15, 0.0)")
if "var link_entries: Array" not in s:
    s = s.replace("var link_nodes: Array = []", "var link_nodes: Array = []\nvar link_entries: Array = []")

# 4) build 时记录 base_pos/size/link 端点
s = s.replace('''		mmi.set_meta("label", str(nd.get("label", "")))''',
'''		mmi.set_meta("label", str(nd.get("label", "")))
		mmi.set_meta("base_pos", pos)
		mmi.set_meta("size", size)''')
s = s.replace('''		var mmi2 := _make_link(pa, pb, LINK_CUBE * (0.7 + 0.5 * w), col2)
		cube_root.add_child(mmi2)
		link_nodes.append(mmi2)''',
'''		var cube_sz := LINK_CUBE * (0.7 + 0.5 * w)
		var mmi2 := _make_link(pa, pb, cube_sz, col2)
		cube_root.add_child(mmi2)
		link_nodes.append(mmi2)
		link_entries.append({"mmi": mmi2, "a": pa, "b": pb, "cube": cube_sz,
			"points": mmi2.get_meta("points", [])})''')

# 5) _make_link 存 points meta
s = s.replace('''	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _root_material()
	mmi.custom_aabb = AABB(Vector3(-6, -6, -6), Vector3(12, 12, 12))
	mmi.extra_cull_margin = 3.0
	return mmi


func _frame_camera''',
'''	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _root_material()
	mmi.custom_aabb = AABB(Vector3(-6, -6, -6), Vector3(12, 12, 12))
	mmi.extra_cull_margin = 3.0
	mmi.set_meta("points", points)
	mmi.set_meta("cube_size", cube_size)
	return mmi


func _frame_camera''')

# 6) _process 推进生长；_frame_camera 设 ref
s = s.replace('''func _ready() -> void:
	set_process(true)''',
'''func _ready() -> void:
	set_process(true)


func _process(delta: float) -> void:
	if grow_amount < _grow_target:
		grow_amount = minf(_grow_target, grow_amount + delta * 0.85)
		_apply_growth()''')

s = s.replace('''	_cam_center = (lo + hi) * 0.5
	_cam_dist = maxf(2.6, (hi - lo).length() * 1.15)''',
'''	_cam_center = (lo + hi) * 0.5
	_cam_dist = maxf(2.6, (hi - lo).length() * 1.15)
	_grow_dist_ref = maxf(1.2, (hi - lo).length())''')

# 7) clear 清空 link_entries
s = s.replace("	node_nodes.clear()\n	link_nodes.clear()\n	picked_id = \"\"",
              "	node_nodes.clear()\n	link_nodes.clear()\n	link_entries.clear()\n	picked_id = \"\"")

p.write_text(s, encoding="utf-8")
print("growth wired into root view")
