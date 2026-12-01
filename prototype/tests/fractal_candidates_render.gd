extends SceneTree
## 分形候选渲染：6 种样式 × 2 种状态 + 2 张体素人像合成。
## 输出 base64 PNG 到 stdout（由 tools/capture_fractals.py 解码落盘）。

const AVATAR = preload("res://voxel_avatar.gd")
const FACTORY = preload("res://resident_factory.gd")

const W := 900
const H := 600

const STYLES := [
	{"id": "a_dendrite", "name": "枝丝", "shader": "res://shaders/fractal_styles/a_dendrite.gdshader", "voxel_px": 18.0},
	{"id": "b_lattice", "name": "晶格", "shader": "res://shaders/fractal_styles/b_lattice.gdshader", "voxel_px": 16.0},
	{"id": "c_circuit", "name": "走线", "shader": "res://shaders/fractal_styles/c_circuit.gdshader", "voxel_px": 15.0},
	{"id": "d_strata", "name": "地层", "shader": "res://shaders/fractal_styles/d_strata.gdshader", "voxel_px": 14.0},
	{"id": "e_mycelium", "name": "菌丝", "shader": "res://shaders/fractal_styles/e_mycelium.gdshader", "voxel_px": 13.0},
	{"id": "f_mirror_hall", "name": "镜厅", "shader": "res://shaders/fractal_styles/f_mirror_hall.gdshader", "voxel_px": 12.0},
]

const STATES := {
	"calm": {"frag": 0.18, "occl": 0.10, "energy": 0.25, "nodes": 0.20, "seed": 0.31},
	"tense": {"frag": 0.82, "occl": 0.62, "energy": 0.85, "nodes": 0.75, "seed": 0.31},
}

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		print("FRACTAL_RENDER skipped: headless")
		quit(0)
		return
	root.size = Vector2i(W, H)

	var images: Dictionary = {}
	for st in STYLES:
		for state_name in ["calm", "tense"]:
			var img := await _render_style(st, str(state_name))
			if img == null:
				print("FRACTAL_RENDER miss %s_%s" % [st["id"], state_name])
				continue
			var key := "%s_%s" % [st["id"], state_name]
			images[key] = img
			var png := img.save_png_to_buffer()
			print("FRACTAL_PNG %s %d bytes" % [key, png.size()])
			print("PAYLOAD " + key + " " + Marshalls.raw_to_base64(png))

	# 体素人像合成：站在分形场前面
	var person: Dictionary = {}
	var factory = FACTORY.new()
	factory.setup(20261108)
	var roster: Array = factory.make_roster(8, 20261108)
	if not roster.is_empty():
		person = roster[0]

	for combo in [["a_dendrite_calm", "a_dendrite_voxel"], ["f_mirror_hall_tense", "f_mirror_hall_voxel"]]:
		var base_key: String = combo[0]
		if not images.has(base_key):
			continue
		var base_img: Image = (images[base_key] as Image).duplicate()
		var avatar_img := await _render_avatar(person)
		if avatar_img == null:
			continue
		base_img.blend_rect(avatar_img, Rect2i(0, 0, W, H), Vector2i(0, 0))
		var png := base_img.save_png_to_buffer()
		print("FRACTAL_PNG %s %d bytes" % [combo[1], png.size()])
		print("PAYLOAD " + str(combo[1]) + " " + Marshalls.raw_to_base64(png))

	print("FRACTAL_RENDER done")
	quit(0)


func _render_style(st: Dictionary, state_name: String) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(W, H)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.transparent_bg = false
	root.add_child(vp)

	var shader: Shader = load(str(st["shader"]))
	if shader == null:
		print("FRACTAL_RENDER shader_missing ", st["shader"])
		vp.queue_free()
		return null
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var rect := ColorRect.new()
	rect.material = mat
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vp.add_child(rect)

	var s: Dictionary = STATES[state_name]
	mat.set_shader_parameter("frag", float(s["frag"]))
	mat.set_shader_parameter("occl", float(s["occl"]))
	mat.set_shader_parameter("energy", float(s["energy"]))
	mat.set_shader_parameter("nodes", float(s["nodes"]))
	mat.set_shader_parameter("seed", float(s["seed"]))
	mat.set_shader_parameter("voxel_px", float(st.get("voxel_px", 16.0)))

	for i in range(8):
		await process_frame
	var img: Image = vp.get_texture().get_image()
	vp.queue_free()
	await process_frame
	return img


func _render_avatar(person: Dictionary) -> Image:
	if (person as Dictionary).is_empty() or (person.get("avatar", {}) as Dictionary).is_empty():
		return null
	var vp := SubViewport.new()
	vp.size = Vector2i(W, H)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.transparent_bg = true
	root.add_child(vp)

	var world := Node3D.new()
	vp.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, 38, 0)
	sun.light_energy = 1.5
	world.add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(12, -140, 0)
	rim.light_energy = 0.9
	rim.light_color = Color("a4c6a8")
	world.add_child(rim)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.30, 0.38, 0.36)
	e.ambient_light_energy = 0.8
	env.environment = e
	world.add_child(env)

	var builder = AVATAR.new()
	world.add_child(builder)
	for i in range(4):
		await process_frame
	builder.build_rig(person.avatar, {"fatigue": 20, "wellness": 90, "sick": false,
		"injured": false, "anger": 30, "build": 1.0}, "lean", 0.030)
	for i in range(6):
		await process_frame

	var b: Vector3 = builder.bounds()
	var cam := Camera3D.new()
	cam.fov = 34.0
	world.add_child(cam)
	# 人放在画面右侧三分之一，左侧留给分形
	cam.position = Vector3(b.y * 1.10, b.y * 0.52, b.y * 1.95)
	cam.look_at(Vector3(0.0, b.y * 0.50, 0.0), Vector3.UP)
	cam.h_offset = -b.y * 0.42
	cam.current = true

	for i in range(10):
		await process_frame
	var img: Image = vp.get_texture().get_image()
	vp.queue_free()
	await process_frame
	return img