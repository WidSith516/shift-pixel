extends SceneTree
## roster_poses — 随机角色全身 × 多姿态 × 多朝向，检查移动与朝向问题。
##   state__<i>__<state>   8 个角色 × 4 姿态（idle/walk/sit/reach），朝向 0°
##   facing__<i>__<deg>    4 个角色 × 4 朝向（0/90/180/270），walk 姿态

const AVATAR = preload("res://voxel_avatar.gd")
const SHAPE = preload("res://body_shape.gd")
const FACT = preload("res://resident_factory.gd")

const STATES := ["idle", "walk", "sit", "reach"]
const YAWS := [0.0, 90.0, 180.0, 270.0]

var _root: Window
var _cam: Camera3D
var _rig
var _out: Array = []
var _roster: Array = []

func _initialize() -> void:
	_root = get_root()
	_build_stage()
	var f = FACT.new()
	f.setup(20261113)
	_roster = f.make_roster(12, 20261113)
	print("ROSTER size=", _roster.size())
	# 姿态表：前 8 个角色 × 4 姿态
	for i in range(mini(8, _roster.size())):
		for st in STATES:
			await _shoot("state__%02d__%s" % [i, str(st)], i, str(st), 0.0)
	# 朝向表：前 4 个角色 × 4 朝向（walk）
	for i in range(mini(4, _roster.size())):
		for yaw in YAWS:
			await _shoot("facing__%02d__%03d" % [i, int(yaw)], i, "walk", float(yaw))
	print("POSES done | shots=%d" % _out.size())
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
	key.rotation_degrees = Vector3(-48, -30, 0)
	key.light_color = Color("ffeacb")
	key.light_energy = 1.30
	world.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-16, 150, 0)
	fill.light_color = Color("cfd9e6")
	fill.light_energy = 0.55
	world.add_child(fill)
	var floor_mi := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(6, 6)
	floor_mi.mesh = q
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("232c35")
	floor_mi.material_override = fm
	floor_mi.position.y = -0.01
	world.add_child(floor_mi)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = 1.95
	_cam.position = Vector3(1.15, 1.02, 2.10)
	_cam.look_at(Vector3(0.0, 0.92, 0.0), Vector3.UP)
	_cam.current = true
	world.add_child(_cam)
	_rig = AVATAR.new()
	world.add_child(_rig)

func _avatar_of(i: int) -> Dictionary:
	var p: Dictionary = _roster[i]
	return p.get("avatar", {})

## 按部件真实包围盒取景（与之前验证有效的做法一致）
func _frame_for(av: Dictionary) -> void:
	var pal := {"skin": Color(0.78, 0.65, 0.55), "hair": Color(0.4, 0.4, 0.4),
		"cloth": Color(0.3, 0.34, 0.3), "trouser": Color(0.25, 0.27, 0.28),
		"shoe": Color(0.12, 0.12, 0.13), "trim": Color(0.6, 0.5, 0.3)}
	var parts: Array = SHAPE.build_person(av,
		{"build": float(av.get("build", 1.0)),
		 "sex": str(av.get("sex", "neutral"))}, pal)
	var lo := Vector3(1.0e9, 1.0e9, 1.0e9)
	var hi := Vector3(-1.0e9, -1.0e9, -1.0e9)
	for p in parts:
		var d: Dictionary = p
		var c: Vector3 = d.get("center", Vector3.ZERO)
		var sz: Vector3 = d.get("size", Vector3.ZERO)
		lo = Vector3(minf(lo.x, c.x - sz.x * 0.5), minf(lo.y, c.y - sz.y * 0.5),
			minf(lo.z, c.z - sz.z * 0.5))
		hi = Vector3(maxf(hi.x, c.x + sz.x * 0.5), maxf(hi.y, c.y + sz.y * 0.5),
			maxf(hi.z, c.z + sz.z * 0.5))
	if hi.y < lo.y:
		return
	var cy: float = (lo.y + hi.y) * 0.5
	var ext: float = maxf(hi.y - lo.y, hi.x - lo.x) * 1.20
	_cam.size = clampf(ext, 0.5, 2.6)
	_cam.position = Vector3(0.95, cy + ext * 0.02, 1.75)
	_cam.look_at(Vector3(0.0, cy, 0.0), Vector3.UP)

func _shoot(name: String, idx: int, state: String, yaw: float) -> void:
	var av := _avatar_of(idx)
	var body := {"fatigue": 20.0, "wellness": 78.0, "sick": false,
		"injured": false, "anger": 12.0}
	_rig.build_rig(av, body, state, 0.026)
	# 先推进一帧：相机变换在新一帧才生效，否则第一张会用上一张的取景
	await process_frame
	# 姿态推进到固定相位，保证同一姿态每次一致
	if _rig.rig != null:
		_rig.rig.anim_clock = 0.0
		_rig.rig.anim_speed = 1.0
		_rig.rig.animate(0.85)
	(_rig as Node3D).rotation.y = deg_to_rad(yaw)
	_frame_for(av)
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