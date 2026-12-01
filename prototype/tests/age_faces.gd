extends SceneTree
## age_faces — 年龄谱系验收：同一套参数，只改 age_ratio，看脸是否真的随年龄变化。
## 12 张：年龄 0.05 → 0.92 递增，前 6 女性 / 后 6 男性，体型轮换。

const AVATAR = preload("res://voxel_avatar.gd")
const SHAPE = preload("res://body_shape.gd")

var _root: Window
var _cam: Camera3D
var _rig
var _out: Array = []

func _initialize() -> void:
	_root = get_root()
	_build_stage()
	var ages := [0.05, 0.20, 0.35, 0.50, 0.65, 0.80, 0.05, 0.20, 0.35, 0.50, 0.65, 0.80]
	var sexes := ["female", "female", "female", "female", "female", "female",
		"male", "male", "male", "male", "male", "male"]
	var builds := ["lanky", "pear", "oval_na", "broad_shoulder", "stocky", "hunched",
		"lanky", "broad_shoulder", "muscular", "stocky", "hunched", "stocky"]
	var b2 := ["lanky", "pear", "broad_shoulder", "broad_shoulder", "stocky", "hunched",
		"lanky", "broad_shoulder", "muscular", "stocky", "hunched", "stocky"]
	for i in range(12):
		var av := {
			"id": "age_%02d" % i, "sex": sexes[i], "build": 1.0,
			"culture": "zh_mainland", "age_ratio": float(ages[i]),
			"build_type": str(b2[i]),
			"hair": {"id": "hair_crop"},
			"hair_color": {"id": "c", "color": "3a2a1e"},
			"hair_highlight": "none",
			"clothing": {"id": "cloth_scrubs", "thickness": 0.03, "sleeves": true},
			"proportions": {"height_m": 1.72, "torso_h": 0.58, "leg_h": 0.62, "arm_h": 0.57,
				"leg_ratio": 0.38, "shoulder_mult": 1.0, "hip_mult": 1.0,
				"limb_mult": 1.0, "chest_mult": 1.0, "build": 1.0},
		}
		await _shoot("age%02d" % i, av)
	print("AGEFACES done | shots=%d" % _out.size())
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
	_cam.size = 0.38
	_cam.position = Vector3(0.09, SHAPE.Y_HEAD_BOTTOM + 0.125, 0.95)
	_cam.look_at(Vector3(0.0, SHAPE.Y_HEAD_BOTTOM + 0.125, 0.05), Vector3.UP)
	_cam.current = true
	world.add_child(_cam)
	_rig = AVATAR.new()
	world.add_child(_rig)

## 按骨骼实际的头部位置对准相机：不同体型（lanky/stocky…）会改变骨架高度，
## 固定相机会把头顶推出画外。
func _aim_at_head(margin: float = 0.11) -> void:
	var head_y: float = SHAPE.Y_HEAD_BOTTOM + 0.115
	if _rig != null and _rig.rig != null and _rig.rig.bones.has("head"):
		head_y = (_rig.rig.bones["head"] as Node3D).global_position.y + margin
	_cam.position = Vector3(0.09, head_y, 0.95)
	_cam.look_at(Vector3(0.0, head_y, 0.05), Vector3.UP)

func _shoot(name: String, av: Dictionary) -> void:
	_rig.build_rig(av, {"fatigue": 12, "wellness": 82, "sick": false,
		"injured": false, "anger": 10}, "idle", 0.020)
	# 必须先推进一帧：骨架的 global transform 在 build 当帧还没更新，
	# 直接读 head 位置会算错，第一张图就会偏出画面。
	await process_frame
	_aim_at_head(0.105)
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