extends SceneTree
## face_gallery_20 — 20 张女性脸（不同脸型/鼻型/肤色/眼型），用于人眼验收。

const AVATAR = preload("res://voxel_avatar.gd")
const SHAPE = preload("res://body_shape.gd")

var _root: Window
var _cam: Camera3D
var _rig
var _out: Array = []

func _initialize() -> void:
	_root = get_root()
	_build_stage()
	var face_ids: Array = SHAPE.FACE_SHAPES.keys()
	var nose_ids: Array = SHAPE.NOSE_TYPES.keys()
	var eye_ids: Array = SHAPE.EYE_STYLES.keys()
	var brow_ids: Array = SHAPE.BROW_STYLES.keys()
	face_ids.sort()
	nose_ids.sort()
	eye_ids.sort()
	brow_ids.sort()
	for i in range(20):
		var av := {
			"id": "gallery_%02d" % i, "sex": "female", "build": 1.0,
			"culture": ["zh_mainland", "zh_south", "slavic", "latin_west"][i % 4],
			"face_shape": str(face_ids[i % face_ids.size()]),
			"nose_type": str(nose_ids[i % nose_ids.size()]),
			"eye_style": str(eye_ids[(i * 3) % eye_ids.size()]),
			"brow_style": str(brow_ids[(i * 5) % brow_ids.size()]),
			# 脸部验收图关闭挑染，避免发色块干扰鼻/眼/脸型判断。
			"hair_highlight": "none",
			# 前10张无发遮挡，专门验收鼻/嘴/下颌；后10张用女性长发/编发验收成品观感。
			"hair": ({"id": "hair_none"} if i < 10 else
				[{"id": "hair_side_part_long"}, {"id": "hair_long_braid"},
				 {"id": "hair_half_up"}, {"id": "hair_twin_braids"},
				 {"id": "hair_long_wavy"}][(i - 10) % 5]),
			"hair_color": {"id": "c", "color": "241f1c"},
			"clothing": {"id": "cloth_scrubs", "thickness": 0.03, "sleeves": false},
			"proportions": {"height_m": 1.70, "torso_h": 0.58, "leg_h": 0.62, "arm_h": 0.57,
				"leg_ratio": 0.38, "shoulder_mult": 1.0, "hip_mult": 1.0,
				"limb_mult": 1.0, "chest_mult": 1.0, "build": 1.0},
		}
		await _shoot("face%02d" % i, av)
	print("FACEGAL done | shots=%d" % _out.size())
	quit(0)

func _build_stage() -> void:
	var world := Node3D.new()
	_root.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("161d24")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("cfc0aa")
	e.ambient_light_energy = 1.05
	env.environment = e
	world.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-46, -22, 0)
	key.light_color = Color("fff2df")
	key.light_energy = 1.30
	world.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-12, 160, 0)
	fill.light_color = Color("c8d8ea")
	fill.light_energy = 0.55
	world.add_child(fill)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	# 0.42m 纵向视野完整容纳颅顶、下巴和少量颈部；旧值 0.285m 小于发型+头部总高，
	# 源帧在裁切之前已经截掉颅顶/下巴，后处理无法救回。
	_cam.size = 0.42
	_cam.position = Vector3(0.045, SHAPE.Y_HEAD_BOTTOM + 0.115, 0.94)
	_cam.look_at(Vector3(0.0, SHAPE.Y_HEAD_BOTTOM + 0.115, 0.045), Vector3.UP)
	_cam.current = true
	world.add_child(_cam)
	_rig = AVATAR.new()
	world.add_child(_rig)

func _shoot(name: String, av: Dictionary) -> void:
	_rig.build_rig(av, {"fatigue": 10, "wellness": 85, "sick": false,
		"injured": false, "anger": 10}, "idle", 0.020)
	for i in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = _root.get_texture().get_image()
	img = _crop_projected_head(img)
	_out.append(name)
	print("PAYLOAD %s %s" % [name, Marshalls.raw_to_base64(img.save_png_to_buffer())])

func _crop_projected_head(img: Image) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	var bg := Color("161d24")
	# 由相机把真实头部世界坐标投影成像素框。Y_TOP 额外留 8cm 供发型，
	# Y_BOTTOM 留到颈根，左右各 16cm，保证耳、下巴、发顶完整。
	var p_top: Vector2 = _cam.unproject_position(Vector3(0.0, SHAPE.Y_HEAD_TOP + 0.080, 0.02))
	var p_bottom: Vector2 = _cam.unproject_position(Vector3(0.0, SHAPE.Y_HEAD_BOTTOM - 0.045, 0.02))
	var p_left: Vector2 = _cam.unproject_position(Vector3(-0.160, SHAPE.Y_HEAD_BOTTOM + 0.120, 0.02))
	var p_right: Vector2 = _cam.unproject_position(Vector3(0.160, SHAPE.Y_HEAD_BOTTOM + 0.120, 0.02))
	var x0 := clampi(int(floor(minf(p_left.x, p_right.x))) - 8, 0, w - 1)
	var x1 := clampi(int(ceil(maxf(p_left.x, p_right.x))) + 8, x0 + 1, w)
	var y0 := clampi(int(floor(minf(p_top.y, p_bottom.y))) - 8, 0, h - 1)
	var y1 := clampi(int(ceil(maxf(p_top.y, p_bottom.y))) + 8, y0 + 1, h)
	var sub := img.get_region(Rect2i(Vector2i(x0, y0), Vector2i(x1 - x0, y1 - y0)))
	if sub.get_format() != Image.FORMAT_RGBA8:
		sub.convert(Image.FORMAT_RGBA8)
	# 等比缩放，宽高都必须放进 430×430；旧逻辑只按高度缩放，宽脸会横向被切。
	var scale := minf(430.0 / maxf(1.0, float(sub.get_height())),
		430.0 / maxf(1.0, float(sub.get_width())))
	var out_w := maxi(1, int(round(float(sub.get_width()) * scale)))
	var out_h := maxi(1, int(round(float(sub.get_height()) * scale)))
	if out_w != sub.get_width() or out_h != sub.get_height():
		sub.resize(out_w, out_h, Image.INTERPOLATE_NEAREST)
	var canvas := Image.create(460, 460, false, Image.FORMAT_RGBA8)
	canvas.fill(bg)
	canvas.blit_rect(sub, Rect2i(Vector2i.ZERO, sub.get_size()),
		Vector2i((460 - sub.get_width()) / 2, (460 - sub.get_height()) / 2))
	return canvas