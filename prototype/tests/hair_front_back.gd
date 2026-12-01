extends SceneTree
## hair_front_back — 每款发型的**正面 + 背面**两视角渲染。
## 取景按「头 + 头发」的真实包围盒，所以到腰/到脚的超长发也能完整入画。

const AVATAR = preload("res://voxel_avatar.gd")
const SHAPE = preload("res://body_shape.gd")
const HAIRGEN = preload("res://avatar_hair.gd")

var _root: Window
var _cam: Camera3D
var _rig
var _out: Array = []

func _initialize() -> void:
	_root = get_root()
	_build_stage()
	var pj = JSON.parse_string(FileAccess.get_file_as_string("res://data/avatar/parts.json"))
	var hairs: Array = (pj.get("hair", []) as Array) if pj is Dictionary else []
	for h in hairs:
		var hid := str((h as Dictionary).get("id", ""))
		if hid == "":
			continue
		await _shoot("fb__" + hid + "__front", hid, 0.0)
		await _shoot("fb__" + hid + "__back", hid, 180.0)
	print("HAIRFB done | shots=%d" % _out.size())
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
	e.ambient_light_energy = 1.15
	env.environment = e
	world.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-46, -26, 0)
	key.light_color = Color("fff4e2")
	key.light_energy = 1.20
	world.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-12, 156, 0)
	fill.light_color = Color("c8d8ea")
	fill.light_energy = 0.60
	world.add_child(fill)
	var back := DirectionalLight3D.new()
	back.rotation_degrees = Vector3(-40, 24, 0)
	back.light_color = Color("ffe8d0")
	back.light_energy = 0.85
	world.add_child(back)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.current = true
	world.add_child(_cam)
	_rig = AVATAR.new()
	world.add_child(_rig)

func _avatar(hair_id: String) -> Dictionary:
	return {"id": "fb_" + hair_id, "sex": "neutral", "build": 1.0,
		"culture": "zh_mainland", "age_ratio": 0.30, "build_type": "slouched",
		"hair": {"id": hair_id}, "hair_color": {"id": "c", "color": "8a8a8a"},
		"hair_highlight": "none",
		"clothing": {"id": "cloth_scrubs", "thickness": 0.03, "sleeves": true},
		"proportions": {"height_m": 1.72, "torso_h": 0.58, "leg_h": 0.62, "arm_h": 0.57,
			"leg_ratio": 0.38, "shoulder_mult": 1.0, "hip_mult": 1.0,
			"limb_mult": 1.0, "chest_mult": 1.0, "build": 1.0}}

func _shoot(name: String, hair_id: String, yaw_deg: float) -> void:
	var av := _avatar(hair_id)
	_rig.build_rig(av, {"fatigue": 8, "wellness": 88, "sick": false,
		"injured": false, "anger": 8}, "idle", 0.020)
	await process_frame
	_frame(av, yaw_deg)
	for i in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = _root.get_texture().get_image()
	img = _crop(img)
	var yaw := deg_to_rad(yaw_deg)
	var dir := Vector3(sin(yaw), 0.0, cos(yaw))
	# 背面视角要有光，否则后脑一片黑
	_out.append(name)
	print("PAYLOAD %s %s" % [name, Marshalls.raw_to_base64(img.save_png_to_buffer())])

## 按「头+头发」的部件包围盒取景（含长发），保证不裁切
func _frame(av: Dictionary, yaw_deg: float) -> void:
	var parts: Array = SHAPE.build_person(av,
		{"build": 1.0, "sex": "neutral"},
		{"skin": Color(0.78, 0.65, 0.55), "hair": Color(0.55, 0.55, 0.55),
		 "cloth": Color(0.3, 0.34, 0.3), "trouser": Color(0.25, 0.27, 0.28),
		 "shoe": Color(0.12, 0.12, 0.13), "trim": Color(0.5, 0.55, 0.5)})
	var lo := Vector3(1.0e9, 1.0e9, 1.0e9)
	var hi := Vector3(-1.0e9, -1.0e9, -1.0e9)
	for p in parts:
		var d: Dictionary = p
		var bn := str(d.get("bone", ""))
		var sl := str(d.get("slot", ""))
		if bn != "head" and not sl.begins_with("hair"):
			continue
		var c: Vector3 = d.get("center", Vector3.ZERO)
		var sz: Vector3 = d.get("size", Vector3.ZERO)
		lo = Vector3(minf(lo.x, c.x - sz.x * 0.5), minf(lo.y, c.y - sz.y * 0.5),
			minf(lo.z, c.z - sz.z * 0.5))
		hi = Vector3(maxf(hi.x, c.x + sz.x * 0.5), maxf(hi.y, c.y + sz.y * 0.5),
			maxf(hi.z, c.z + sz.z * 0.5))
	if hi.y < lo.y:
		return
	var ext: float = maxf(hi.y - lo.y, (hi.x - lo.x)) * 1.12
	_cam.size = clampf(ext, 0.30, 1.95)
	# 顶部对齐：把包围盒顶端钉在画面上缘，避免下半幅被肩膀/衣服占满
	var cy: float = hi.y + 0.015 - _cam.size * 0.5
	# 相机始终在 +z 侧；背面视角通过把角色转向 180° 实现
	_cam.position = Vector3(0.0, cy, 1.4)
	_cam.look_at(Vector3(0.0, cy, 0.0), Vector3.UP)
	if _rig != null:
		(_rig as Node3D).rotation.y = deg_to_rad(yaw_deg)

func _crop(img: Image) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	var bg := Color("161d24")
	var side := mini(w, h)
	var src := img.get_region(Rect2i(
		Vector2i((w - side) / 2, (h - side) / 2), Vector2i(side, side)))
	if src.get_format() != Image.FORMAT_RGBA8:
		src.convert(Image.FORMAT_RGBA8)
	src.resize(400, 400, Image.INTERPOLATE_NEAREST)
	var canvas := Image.create(400, 400, false, Image.FORMAT_RGBA8)
	canvas.fill(bg)
	canvas.blit_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i.ZERO)
	return canvas
