extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(0); return
	root.size = Vector2i(640, 480)
	var vp := SubViewport.new()
	vp.size = Vector2i(640, 480)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 0, 3), Vector3.ZERO, Vector3.UP)
	cam.current = true
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 25, 0)
	sun.light_energy = 2.0
	vp.add_child(sun)

	# C: 普通 MeshInstance3D 红球
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 0, 0)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	vp.add_child(mi)

	# A: MultiMesh + BoxMesh + StandardMaterial 顶点色
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*0.5), Vector3(1.2, 0, 0)))
	mm.set_instance_color(0, Color(0, 1, 0))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var sm2 := StandardMaterial3D.new()
	sm2.vertex_color_use_as_albedo = true
	sm2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mmi.material_override = sm2
	vp.add_child(mmi)

	for i in range(20): await process_frame
	var img: Image = vp.get_texture().get_image()
	print("CENTER=", img.get_pixel(320, 240))
	print("RIGHT=", img.get_pixel(420, 240))
	quit(0)
