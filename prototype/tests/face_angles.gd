extends SceneTree
## face_angles — 多角度脸部渲染，用来验收「面部连续」而不是只看正面。
## 4 个角色 × 5 个视角（正 / 3-4 侧 / 侧 / 背 / 俯）= 20 张。

const AVATAR = preload("res://voxel_avatar.gd")
const SHAPE = preload("res://body_shape.gd")

const FACES := [
	{"hair": "hair_none", "sex": "female", "face": "oval", "nose": "straight"},
	{"hair": "hair_crop", "sex": "male", "face": "square", "nose": "wide"},
	{"hair": "hair_side_part_long", "sex": "female", "face": "heart", "nose": "upturned"},
	{"hair": "hair_bun", "sex": "female", "face": "round", "nose": "aquiline"},
]
const ANGLES := [
	{"name": "front", "yaw": 0.0, "pitch": 0.0},
	{"name": "threequarter", "yaw": 38.0, "pitch": 6.0},
	{"name": "profile", "yaw": 90.0, "pitch": 6.0},
	{"name": "back", "yaw": 180.0, "pitch": 6.0},
	{"name": "top", "yaw": 12.0, "pitch": 48.0},
]

var _root: Window
var _cam: Camera3D
var _rig
var _center := Vector3(0.0, SHAPE.Y_HEAD_BOTTOM + 0.115, 0.0)
var _out: Array = []

func _initialize() -> void:
	_root = get_root()
	_build_stage()
	for fi in range(FACES.size()):
		var cfg: Dictionary = FACES[fi]
		for ai in range(ANGLES.size()):
			var ang: Dictionary = ANGLES[ai]
			_set_cam(float(ang.yaw), float(ang.pitch))
			await _shoot("a%02d_%s" % [fi, str(ang.name)], cfg)
	print("ANGLES done | shots=%d" % _out.size())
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
	e.ambient_light_energy = 1.20
	env.environment = e
	world.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, -30, 0)
	key.light_color = Color("fff4e2")
	key.light_energy = 1.15
	world.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-14, 155, 0)
	fill.light_color = Color("c8d8ea")
	fill.light_energy = 0.60
	world.add_child(fill)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = 0.34
	_cam.current = true
	world.add_child(_cam)
	_rig = AVATAR.new()
	world.add_child(_rig)

func _set_cam(yaw_deg: float, pitch_deg: float) -> void:
	var yaw := deg_to_rad(yaw_deg)
	var pitch := deg_to_rad(pitch_deg)
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	_cam.position = _center + dir * 1.2
	_cam.look_at(_center, Vector3.UP)

func _shoot(name: String, cfg: Dictionary) -> void:
	var av := {
		"id": "ang_%s" % name, "sex": str(cfg.sex), "build": 1.0,
		"culture": "zh_mainland",
		"face_shape": str(cfg.face), "nose_type": str(cfg.nose),
		"eye_style": "almond", "brow_style": "straight",
		"hair_highlight": "none",
		"hair": {"id": str(cfg.hair)}, "hair_color": {"id": "c", "color": "2a211c"},
		"clothing": {"id": "cloth_scrubs", "thickness": 0.03, "sleeves": false},
		"proportions": {"height_m": 1.70, "torso_h": 0.58, "leg_h": 0.62, "arm_h": 0.57,
			"leg_ratio": 0.38, "shoulder_mult": 1.0, "hip_mult": 1.0,
			"limb_mult": 1.0, "chest_mult": 1.0, "build": 1.0},
	}
	_rig.build_rig(av, {"fatigue": 8, "wellness": 88, "sick": false,
		"injured": false, "anger": 8}, "idle", 0.020)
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
	# 正交视野的垂直范围就是 _cam.size（0.34m），所以取**视口短边的中心正方形**，
	# 正好覆盖整个头部；按固定像素数裁会变成过度放大的特写。
	var side := mini(w, h)
	var src := img.get_region(Rect2i(
		Vector2i((w - side) / 2, (h - side) / 2), Vector2i(side, side)))
	if src.get_format() != Image.FORMAT_RGBA8:
		src.convert(Image.FORMAT_RGBA8)
	if side != 440:
		src.resize(440, 440, Image.INTERPOLATE_NEAREST)
	var canvas := Image.create(440, 440, false, Image.FORMAT_RGBA8)
	canvas.fill(bg)
	canvas.blit_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i.ZERO)
	return canvas