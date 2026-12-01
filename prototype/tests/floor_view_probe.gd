extends SceneTree
## floor_view_probe — 分层可见规则（对齐结论）
##   all          全部可见
##   focus_room   当前层不透明，其余半透明
##   focus_floor  上方层隐藏，下方层透明
##   top_down     只显示当前层

const WORLD = preload("res://live_world.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("FV PASS | ", label)
	else:
		failures.append(label)
		printerr("FV FAIL | ", label)

func _initialize() -> void:
	var w = WORLD.new()
	get_root().add_child(w)
	await process_frame
	# 没有 habitat 时 refresh 会 early-return，这里直接验证 API 与状态机
	check(w.has_method("set_floor_view"), "api_present")
	check(w.has_method("apply_floor_view"), "apply_present")
	check(str(w.floor_view_mode) == "focus_floor",
		"default_is_focus_floor:%s" % str(w.floor_view_mode))

	# 人工构造 4 个楼层节点，验证每种模式的可见性/透明度规则
	w.floor_nodes.clear()
	for i in range(4):
		var n := Node3D.new()
		w.add_child(n)
		var mi := MeshInstance3D.new()
		var mat := StandardMaterial3D.new()
		mi.material_override = mat
		n.add_child(mi)
		w.floor_nodes[i] = n
	check(w.floor_nodes.size() == 4, "floor_nodes_ready:4")

	var focus := 2
	# all
	w.set_floor_view("all", focus)
	await process_frame
	var all_visible := true
	for i in range(4):
		if not (w.floor_nodes[i] as Node3D).visible:
			all_visible = false
	check(all_visible, "all_shows_every_floor")

	# focus_room：其余层半透明
	w.set_floor_view("focus_room", focus)
	await process_frame
	var ok_room := true
	for i in range(4):
		var mi2 := (w.floor_nodes[i] as Node3D).get_child(0) as MeshInstance3D
		var m2 := mi2.material_override as StandardMaterial3D
		var expect_transparent := (i + 1) != focus
		if expect_transparent and m2.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
			ok_room = false
		if not expect_transparent and m2.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			ok_room = false
	check(ok_room, "focus_room_others_transparent")

	# focus_floor：上方隐藏，下方透明
	w.set_floor_view("focus_floor", focus)
	await process_frame
	var ok_floor := true
	for i in range(4):
		var n3 := w.floor_nodes[i] as Node3D
		var layer := i + 1
		if layer > focus and n3.visible:
			ok_floor = false
		if layer < focus and not n3.visible:
			ok_floor = false
	check(ok_floor, "focus_floor_upper_hidden_lower_visible")
	var low_mi := (w.floor_nodes[0] as Node3D).get_child(0) as MeshInstance3D
	var low_mat := low_mi.material_override as StandardMaterial3D
	check(low_mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA,
		"focus_floor_lower_transparent")

	# top_down：只有当前层
	w.set_floor_view("top_down", focus)
	await process_frame
	var ok_top := true
	for i in range(4):
		var n4 := w.floor_nodes[i] as Node3D
		if (i + 1) == focus:
			if not n4.visible:
				ok_top = false
		elif n4.visible:
			ok_top = false
	check(ok_top, "top_down_only_current")

	# 透明度回到 1.0 时必须关掉 transparent（否则排序开销与半透明假象）
	w.set_floor_view("all", focus)
	await process_frame
	var back_mi := (w.floor_nodes[1] as Node3D).get_child(0) as MeshInstance3D
	var back_mat := back_mi.material_override as StandardMaterial3D
	check(back_mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED,
		"opaque_restores_disabled")

	print("FV SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("FV FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)
