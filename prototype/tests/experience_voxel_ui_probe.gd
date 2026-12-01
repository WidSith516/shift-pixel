extends SceneTree
## Focused UI probe for the restored voxel experience graph.
const SHELL = preload("res://game_shell.gd")
const LAYOUT = preload("res://experience_voxel_layout.gd")

var checks := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("VX PASS | ", label)
	else:
		failures.append(label)
		printerr("VX FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var shell = SHELL.new()
	root.add_child(shell)
	await process_frame
	shell._close_modal()
	shell._show_graph()
	await process_frame
	await process_frame
	var panel = shell.experience_panel
	check(is_instance_valid(shell.experience_frame), "graph_entry_opens_right_detail_page")
	check(panel != null and panel.view != null, "3d_voxel_view_exists")
	if panel == null or panel.view == null:
		print("VX SUMMARY | checks=%d failures=%d" % [checks, failures.size()])
		quit(1)
		return
	check(panel.view.node_nodes.size() >= 4, "root_and_three_main_branches_render")
	var picked := {"id": ""}
	panel.view.node_picked.connect(func(id: String, _kind: String, _label: String): picked["id"] = id)
	for _frame in range(40):
		await process_frame
	var branch_node: MultiMeshInstance3D = panel.view.node_nodes.get("branch_experience")
	var branch_pos: Vector2 = panel.view.camera.unproject_position(branch_node.global_transform * branch_node.get_meta("base_pos", Vector3.ZERO))
	var root_node: MultiMeshInstance3D = panel.view.node_nodes.get("voxel_root")
	var root_pos: Vector2 = panel.view.camera.unproject_position(root_node.global_transform * root_node.get_meta("base_pos", Vector3.ZERO))
	print("VX PROJECTION | root=", root_pos, " experience=", branch_pos, " distance=", root_pos.distance_to(branch_pos), " vp=", panel.viewport.size)
	print("VX WORLD | root=", root_node.get_meta("base_pos", Vector3.ZERO), " experience=", branch_node.get_meta("base_pos", Vector3.ZERO), " camera=", panel.view.camera.position)
	panel.view._try_pick(branch_pos)
	check(str(picked.get("id", "")) == "branch_experience", "voxel_click_hits_experience_branch")
	if panel.active_branch != "experience":
		panel._choose_branch("experience")
	await process_frame
	check(panel.active_branch == "experience", "experience_branch_expands")
	var candidate := ""
	for node in panel.source_data.get("nodes", []):
		var d: Dictionary = node
		if str(d.get("kind", "")) in ["self", "history", "unknown"]:
			candidate = str(d.get("id", ""))
			break
	check(candidate != "", "experience_material_exists")
	if candidate != "":
		panel._on_node_picked(candidate, "hair", "材料")
		check(panel.selected_id == candidate and panel.detail.text.contains("来源"), "material_shows_source_and_boundary")
		panel._on_node_picked(candidate, "hair", "材料")
		await process_frame
		check(panel.expand_sources, "second_click_expands_source_children")
		check(panel.view.node_nodes.has(candidate + "__source") and panel.view.node_nodes.has(candidate + "__limit"), "source_and_limit_voxel_children_render")
	check(panel.turn_slider != null and panel.turn_label.text != "", "timeline_turn_control_exists")
	shell._close_experience_side()
	await process_frame
	check(not is_instance_valid(shell.experience_frame), "close_returns_to_main_console")
	print("VX SUMMARY | checks=%d failures=%d" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
