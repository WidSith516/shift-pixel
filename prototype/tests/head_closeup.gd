extends SceneTree
## head_closeup — 头部特写，正面 / 3-4 侧面 / 背面，用于检查发际线与脸型衔接。

const AVATAR = preload("res://voxel_avatar.gd")
const SHAPE = preload("res://body_shape.gd")

var _root: Window
var _cam: Camera3D
var _rig
var _out: Array = []

func _initialize() -> void:
	_root = get_root()
	_build_stage()
	for cfg in [[0.0, "front"], [38.0, "three_quarter"], [180.0, "back"]]:
		await _shoot(str(cfg[1]), float(cfg[0]))
	print("HEAD done | shots=%d" % _out.size())
	quit(0)

func _build_stage() -> void:
	var world := Node3D.new()
	_root.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("171f27")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("d5c9b5")
	e.ambient_light_energy = 1.12
	env.environment = e
	world.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-40, -28, 0)
	key.light_color = Color("fff3df")
	key.light_energy = 1.22
	world.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-8, 150, 0)
	fill.light_color = Color("ccdae9")
	fill.light_energy = 0.58
	world.add_child(fill)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = 0.34
	_cam.current = true
	world.add_child(_cam)
	_rig = AVATAR.new()
	world.add_child(_rig)

func _shoot(name: String, yaw: float) -> void:
	var av := {"id": "head_" + name, "sex": "female", "build": 1.0,
		"culture": "zh_mainland", "age_ratio": 0.28, "build_type": "slouched",
		"hair": {"id": "hair_side_part_long"},
		"hair_color": {"id": "c", "color": "3a2a1e"}, "hair_highlight": "none",
		"clothing": {"id": "cloth_uniform", "thickness": 0.03, "sleeves": true},
		"proportions": {"height_m": 1.72, "torso_h": 0.58, "leg_h": 0.62, "arm_h": 0.57,
			"leg_ratio": 0.38, "shoulder_mult": 1.0, "hip_mult": 1.0,
			"limb_mult": 1.0, "chest_mult": 1.0, "build": 1.0}}
	_rig.build_rig(av, {"fatigue": 12, "wellness": 88}, "idle", 0.016)
	await process_frame
	(_rig as Node3D).rotation.y = deg_to_rad(yaw)
	var cy: float = SHAPE.Y_HEAD_BOTTOM + 0.115
	_cam.size = 0.34
	_cam.position = Vector3(0.42, cy + 0.02, 1.10)
	_cam.look_at(Vector3(0.0, cy, 0.0), Vector3.UP)
	await process_frame
	for i in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = _root.get_texture().get_image()
	img = _crop(img)
	_out.append(name)
	print("PAYLOAD %s %s" % [name, Marshalls.raw_to_base64(img.save_png_to_buffer())])

func _crop(img: Image) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	var side := mini(w, h)
	var src := img.get_region(Rect2i(
		Vector2i((w - side) / 2, (h - side) / 2), Vector2i(side, side)))
	if src.get_format() != Image.FORMAT_RGBA8:
		src.convert(Image.FORMAT_RGBA8)
	src.resize(520, 520, Image.INTERPOLATE_NEAREST)
	var canvas := Image.create(520, 520, false, Image.FORMAT_RGBA8)
	canvas.fill(Color("171f27"))
	canvas.blit_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i.ZERO)
	return canvas