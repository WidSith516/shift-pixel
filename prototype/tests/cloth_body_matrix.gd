extends SceneTree
## cloth_body_matrix — 服装 × 体型的**适配矩阵**渲染。
## 目的：让"衣服穿在不同身体上是什么样"可以被直接看到（用户反复要求）。
## 输出：每套服装 × 每种体型一张图，label 形如 fit__<cloth>__<build>。

const AVATAR = preload("res://voxel_avatar.gd")
const SHAPE = preload("res://body_shape.gd")

## 要对照的服装（覆盖长/短/无袖/裙装/披风/围裙等不同剪影族）
const CLOTHS := [
	"cloth_labcoat", "cloth_uniform", "cloth_hoodie", "cloth_poncho",
	"cloth_skirt_long", "cloth_dress_floral", "cloth_hi_vis", "cloth_sequin_cape",
	"cloth_leather_apron", "cloth_shirt_rolled",
]

var _root: Window
var _cam: Camera3D
var _rig
var _out: Array = []

func _initialize() -> void:
	_root = get_root()
	_build_stage()
	var builds: Array = SHAPE.BODY_ARCHETYPES.keys()
	builds.sort()
	for cid in CLOTHS:
		for bt in builds:
			await _shoot("fit__%s__%s" % [str(cid).replace("cloth_", ""), str(bt)],
				str(cid), str(bt))
	print("MATRIX done | shots=%d" % _out.size())
	quit(0)

func _build_stage() -> void:
	var world := Node3D.new()
	_root.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("1a222b")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("c4b8a4")
	e.ambient_light_energy = 0.95
	env.environment = e
	world.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-50, -34, 0)
	key.light_color = Color("ffe9c8")
	key.light_energy = 1.35
	world.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 148, 0)
	fill.light_color = Color("cfd9e6")
	fill.light_energy = 0.55
	world.add_child(fill)
	var floor_mi := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(8, 8)
	floor_mi.mesh = q
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("232c35")
	floor_mi.material_override = fm
	floor_mi.position.y = -0.02
	world.add_child(floor_mi)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = 1.95
	_cam.position = Vector3(1.30, 1.44, 2.20)
	_cam.look_at(Vector3(0.0, 0.92, 0.0), Vector3.UP)
	_cam.current = true
	world.add_child(_cam)
	_rig = AVATAR.new()
	world.add_child(_rig)

func _avatar(cloth: String, build_type: String) -> Dictionary:
	return {"id": "fit_%s_%s" % [cloth, build_type], "sex": "female", "build": 1.0,
		"culture": "zh_mainland", "build_type": build_type,
		"hair": {"id": "hair_long_straight"}, "hair_color": {"id": "c", "color": "241f1c"},
		"clothing": {"id": cloth, "thickness": 0.04, "sleeves": true},
		"proportions": {"height_m": 1.72, "torso_h": 0.58, "leg_h": 0.62, "arm_h": 0.57,
			"leg_ratio": 0.38, "shoulder_mult": 1.0, "hip_mult": 1.0,
			"limb_mult": 1.0, "chest_mult": 1.0, "build": 1.0}}

func _shoot(name: String, cloth: String, build_type: String) -> void:
	var av := _avatar(cloth, build_type)
	_rig.build_rig(av, {"fatigue": 20, "wellness": 80, "sick": false,
		"injured": false, "anger": 15}, "idle", 0.020)
	for i in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = _root.get_texture().get_image()
	img = _crop_subject(img)
	_out.append(name)
	print("PAYLOAD %s %s" % [name, Marshalls.raw_to_base64(img.save_png_to_buffer())])

func _crop_subject(img: Image) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	var bg := Color("1a222b")
	var lo := Vector2i(w, h)
	var hi := Vector2i(-1, -1)
	for y in range(0, h, 2):
		for x in range(0, w, 2):
			var c := img.get_pixel(x, y)
			if absf(c.r - bg.r) + absf(c.g - bg.g) + absf(c.b - bg.b) > 0.045:
				lo.x = mini(lo.x, x)
				lo.y = mini(lo.y, y)
				hi.x = maxi(hi.x, x)
				hi.y = maxi(hi.y, y)
	if hi.x < lo.x or hi.y < lo.y:
		return img
	var pad := 14
	var sub := img.get_region(Rect2i(
		Vector2i(maxi(0, lo.x - pad), maxi(0, lo.y - pad)),
		Vector2i(mini(w, hi.x + pad) - maxi(0, lo.x - pad),
			mini(h, hi.y + pad) - maxi(0, lo.y - pad))))
	if sub.get_format() != Image.FORMAT_RGBA8:
		sub.convert(Image.FORMAT_RGBA8)
	var target_h := 620
	var scale := float(target_h) / maxf(1.0, float(sub.get_height()))
	if scale > 1.0:
		sub.resize(maxi(1, int(sub.get_width() * scale)), target_h,
			Image.INTERPOLATE_NEAREST)
	var canvas := Image.create(300, 660, false, Image.FORMAT_RGBA8)
	canvas.fill(bg)
	canvas.blit_rect(sub, Rect2i(Vector2i.ZERO, sub.get_size()),
		Vector2i(maxi(0, (300 - sub.get_width()) / 2), maxi(0, (660 - sub.get_height()) / 2)))
	return canvas