extends SceneTree
const LAYOUT = preload("res://psyche_graph_3d.gd")
const VIEW = preload("res://psyche_graph_3d_view.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(0); return
	root.size = Vector2i(640, 480)
	var vp := SubViewport.new(); vp.size = Vector2i(640,480)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var view = VIEW.new(); vp.add_child(view)
	await process_frame
	var cam: Camera3D = view.camera
	print("CAM inside_tree=", cam.is_inside_tree(), " current=", cam.current)
	print("CAM xform origin=", cam.global_transform.origin)
	print("CAM -Z axis=", -cam.global_transform.basis.z)

	var layout = LAYOUT.new()
	var spec: Dictionary = layout.build({"dimensions":[0.9,0.7,0.8,0.6],
		"evidence":[{"id":"e0","dim":0,"weight":0.8,"age":0.3}],
		"defenses":[], "relations":[]})
	view.build(spec)
	for i in range(10): await process_frame
	print("CAM after build origin=", cam.global_transform.origin)
	var n0: Dictionary = (spec["nodes"] as Array)[0]
	var wp: Vector3 = n0["pos"]
	print("NODE0=", wp, " in front? view_z=", cam.global_transform.affine_inverse() * wp)
	print("GRAPH child count=", view.cube_root.get_child_count() if view.cube_root != null else -1)
	if view.cube_root != null and view.cube_root.get_child_count() > 0:
		var c := view.cube_root.get_child(0) as MultiMeshInstance3D
		print("child0=", c.name, " visible=", c.visible, " layers=", c.layers,
			" aabb=", c.custom_aabb)
		if c.multimesh != null:
			print("  count=", c.multimesh.instance_count,
				" xform0=", c.multimesh.get_instance_transform(0))
	quit(0)
