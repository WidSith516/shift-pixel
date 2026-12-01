extends SceneTree
## expression_faces — 6 种表情 × 男女，验证"不是人人都在笑"。

const AVATAR = preload("res://voxel_avatar.gd")
const SHAPE = preload("res://body_shape.gd")

var _root: Window
var _cam: Camera3D
var _rig
var _out: Array = []

func _initialize() -> void:
	_root = get_root()
	_build_stage()
	var expr := ["neutral", "serious", "tired", "sad", "stern", "gentle"]
	for i in range(expr.size()):
		for sex in ["female", "male"]:
			var av := {
				"id": "exr_%s_%s" % [expr[i], sex], "sex": sex, "build": 1.0,
				"culture": "zh_mainland", "age_ratio": 0.28, "build_type": "slouched",
				"expression": str(expr[i]),
				"hair": {"id": "hair_crop"}, "hair_color": {"id": "c", "color": "3a2a1e"},
				"hair_highlight": "none",
				"clothing": {"id": "cloth_scrubs", "thickness": 0.03, "sleeves": true},
				"proportions": {"height_m": 1.72, "torso_h": 0.58, "leg_h": 0.62,
					"arm_h": 0.57, "leg_ratio": 0.38, "shoulder_mult": 1.0,
					"hip_mult": 1.0, "limb_mult": 1.0, "chest_mult": 1.0, "build": 1.0},
			}
			await _shoot("%s_%s" % [expr[i], sex], av)
	print("EXPR done | shots=%d" % _out.size())
	quit(0)

func _build_stage() -> void:
	var world := Node3D.new()
	_root.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("161d24")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("d8cbb8")
	e.ambient_light_energy = 1.10
	env.environment = e
	world.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-44, -26, 0)
	key.light_color = Color("fff4e2")
	key.light_energy = 1.20
	world.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-12, 152, 0)
	fill.light_color = Color("c8d8ea")
	fill.light_energy = 0.55
	world.add_child(fill)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = 0.37
	_cam.current = true
	world.add_child(_cam)
	_rig = AVATAR.new()
	world.add_child(_rig)

func _aim() -> void:
	var hy: float = SHAPE.Y_HEAD_BOTTOM + 0.100
	if _rig != null and _rig.rig != null and _rig.rig.bones.has("head"):
		hy = (_rig.rig.bones["head"] as Node3D).global_position.y + 0.100
	_cam.position = Vector3(0.08, hy, 0.95)
	_cam.look_at(Vector3(0.0, hy, 0.05), Vector3.UP)

func _shoot(name: String, av: Dictionary) -> void:
	_rig.build_rig(av, {"fatigue": 10, "wellness": 85, "sick": false,
		"injured": false, "anger": 10}, "idle", 0.020)
	await process_frame
	_aim()
	for i in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = _root.get_texture().get_image()
	img = _crop(img)
	_out.append(name)
	print("PAYLOAD %s %s" % [name, Marshalls.raw_to_base64(img.save_png_to_buffer())])

func _crop(img: Image) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	var bg := Color("161d24")
	var side := mini(w, h)
	var src := img.get_region(Rect2i(
		Vector2i((w - side) / 2, (h - side) / 2), Vector2i(side, side)))
	if src.get_format() != Image.FORMAT_RGBA8:
		src.convert(Image.FORMAT_RGBA8)
	src.resize(420, 420, Image.INTERPOLATE_NEAREST)
	var canvas := Image.create(420, 420, false, Image.FORMAT_RGBA8)
	canvas.fill(bg)
	canvas.blit_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i.ZERO)
	return canvas