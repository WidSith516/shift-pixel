extends SceneTree
## detail_check — 三项遗留问题的特写验收
##   arm__<state>        长袖弯肘（袖筒分段 + 肘部球接）
##   drape__<state>      宽松衣物垂布两层（站/坐）
##   strand__<view>      长发发缕细节（正/背）

const AVATAR = preload("res://voxel_avatar.gd")
const SHAPE = preload("res://body_shape.gd")

var _root: Window
var _cam: Camera3D
var _rig
var _out: Array = []

const BASE_AV := {
	"id": "detail_av", "sex": "female", "build": 1.0, "culture": "zh_mainland",
	"age_ratio": 0.32, "build_type": "slouched",
	"hair": {"id": "hair_long_straight"},
	"hair_color": {"id": "c", "color": "3a2a1e"}, "hair_highlight": "none",
	"clothing": {"id": "cloth_uniform", "thickness": 0.03, "sleeves": true,
		"sleeve_len": "long", "loose": 1.10},
	"proportions": {"height_m": 1.72, "torso_h": 0.58, "leg_h": 0.62, "arm_h": 0.57,
		"leg_ratio": 0.38, "shoulder_mult": 1.0, "hip_mult": 1.0,
		"limb_mult": 1.0, "chest_mult": 1.0, "build": 1.0},
}

func _initialize() -> void:
	_root = get_root()
	_build_stage()
	# ① 弯肘
	for st in ["idle", "reach", "carry"]:
		await _shoot("arm__" + str(st), {}, str(st), Vector2(0.42, 0.10), 0.95)
	# ② 垂布
	var loose := {"clothing": {"id": "cloth_loose", "thickness": 0.03,
		"sleeves": true, "sleeve_len": "long", "loose": 1.28}}
	for st2 in ["idle", "sit"]:
		await _shoot("drape__" + str(st2), loose, str(st2), Vector2(0.34, -0.34), 0.86)
	# ③ 发缕
	for view in ["front", "back"]:
		var deg := 0.0 if view == "front" else 180.0
		await _shoot("strand__" + view, {}, "idle", Vector2(0.22, 0.14), 0.40, deg)
	print("DETAIL done | shots=%d" % _out.size())
	quit(0)

func _build_stage() -> void:
	var world := Node3D.new()
	_root.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("1a222b")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("cfc3ae")
	e.ambient_light_energy = 1.05
	env.environment = e
	world.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-46, -32, 0)
	key.light_color = Color("fff1da")
	key.light_energy = 1.25
	world.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-10, 148, 0)
	fill.light_color = Color("c9d8ea")
	fill.light_energy = 0.60
	world.add_child(fill)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.current = true
	world.add_child(_cam)
	_rig = AVATAR.new()
	world.add_child(_rig)

func _shoot(name: String, over: Dictionary, state: String, aim: Vector2,
		size: float, yaw: float = 20.0) -> void:
	var av: Dictionary = BASE_AV.duplicate(true)
	for k in over:
		av[str(k)] = over[k]
	_rig.build_rig(av, {"fatigue": 18, "wellness": 82}, state, 0.022)
	await process_frame
	if _rig.rig != null:
		_rig.rig.anim_clock = 0.0
		_rig.rig.animate(0.62)
	(_rig as Node3D).rotation.y = deg_to_rad(yaw)
	var cy: float = SHAPE.Y_HEAD_BOTTOM + float(aim.y)
	_cam.size = float(size)
	_cam.position = Vector3(float(aim.x) + 0.95, cy, 1.75)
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
	src.resize(420, 420, Image.INTERPOLATE_NEAREST)
	var canvas := Image.create(420, 420, false, Image.FORMAT_RGBA8)
	canvas.fill(Color("1a222b"))
	canvas.blit_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i.ZERO)
	return canvas