extends SceneTree
## 角色隔离渲染：只渲角色，不含 UI。用于结构验证（头/躯干/四肢/腿间隙）。
const AVATAR = preload("res://voxel_avatar.gd")
const FACTORY = preload("res://resident_factory.gd")

const W := 420
const H := 640

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		print("AVATAR_RENDER skipped: headless")
		quit(0)
		return

	var f = FACTORY.new()
	f.setup(20261108)
	var roster: Array = f.make_roster(8, 20261108)

	for i in range(roster.size()):
		await _render_one(roster[i], "avatar_%02d" % (i + 1))
	print("AVATAR_RENDER done")
	quit(0)

func _render_one(person: Dictionary, tag: String) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(W, H)
	vp.own_world_3d = true
	vp.transparent_bg = false
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)

	var holder := Node3D.new()
	vp.add_child(holder)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("0d161c")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("a8bcc0")
	e.ambient_light_energy = 0.9
	env.environment = e
	holder.add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -30, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	holder.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-15, 145, 0)
	fill.light_color = Color("88a2b0")
	fill.light_energy = 0.35
	holder.add_child(fill)

	var builder = AVATAR.new()
	holder.add_child(builder)
	await process_frame
	# 用骨骼方案出图，和捏人页一致；不同岗位给不同姿态，避免 8 张一个样。
	builder.build_rig(person.avatar, {
		"fatigue": int(person.get("fatigue", 0)),
		"wellness": int(person.get("wellness", 100)),
		"sick": bool(person.get("sick", false)),
		"injured": bool(person.get("injured", false)),
		"anger": int(person.get("anger", 20)),
		"build": 1.0,
	}, _pose_for(person), 0.030)
	await process_frame

	var bounds: Vector3 = builder.bounds()
	var cam := Camera3D.new()
	cam.fov = 32.0
	holder.add_child(cam)
	var target_y := bounds.y * 0.52
	var dist := bounds.y * 2.4 + 0.9
	cam.position = Vector3(dist * 0.38, target_y + bounds.y * 0.42, dist * 0.86)
	cam.look_at(Vector3(0.0, target_y, 0.0), Vector3.UP)

	# 地面
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.1, 1.1)
	floor_mi.mesh = pm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color("16242c")
	floor_mi.material_override = fmat
	floor_mi.position = Vector3(0.0, -0.004, 0.0)
	holder.add_child(floor_mi)

	for i in range(6):
		await process_frame

	var img: Image = vp.get_texture().get_image()
	var png := img.save_png_to_buffer()
	print("AVATAR %s %d bytes %s" % [tag, png.size(), str(person.name)])
	print("PAYLOAD " + tag + " " + Marshalls.raw_to_base64(png))
	vp.queue_free()
	await process_frame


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
