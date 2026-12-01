extends SceneTree
## hair_variants — 头发三件事分开预览：
##   style__*  只显示**发型剪影**（中性灰、无染发），用来评估形状
##   colour__* 同一发型 × 不同**发色**
##   dye__*    同一发型 × 不同**挑染/染法**
## 这样"样式"与"着色"在验收层面就是两个独立维度。

const AVATAR = preload("res://voxel_avatar.gd")
const SHAPE = preload("res://body_shape.gd")

const STYLE_NEUTRAL := "8a8a8a"
const DYE_STYLE := "hair_side_part_long"

var _root: Window
var _cam: Camera3D
var _rig
var _out: Array = []

func _initialize() -> void:
	_root = get_root()
	_build_stage()
	var pj = JSON.parse_string(FileAccess.get_file_as_string("res://data/avatar/parts.json"))
	var hairs: Array = (pj.get("hair", []) as Array) if pj is Dictionary else []
	var cols: Array = (pj.get("hair_colors", []) as Array) if pj is Dictionary else []
	var hls: Array = (pj.get("hair_highlights", []) as Array) if pj is Dictionary else []

	for h in hairs:
		var hid := str((h as Dictionary).get("id", ""))
		if hid == "":
			continue
		await _shoot("style__" + hid, hid, STYLE_NEUTRAL, "none")
	for c in cols:
		var cid := str((c as Dictionary).get("id", ""))
		var hex := str((c as Dictionary).get("color", "2a2320"))
		await _shoot("colour__" + cid, DYE_STYLE, hex, "none")
	for v in hls:
		var hs := str((v as Dictionary).get("style", "none"))
		await _shoot("dye__" + str((v as Dictionary).get("id", hs)), DYE_STYLE,
			"3a2a1e", hs)
	print("HAIRVAR done | shots=%d" % _out.size())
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
	key.rotation_degrees = Vector3(-44, -28, 0)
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
	_cam.size = 0.46
	_cam.position = Vector3(0.42, 1.60, 1.05)
	_cam.look_at(Vector3(0.0, 1.545, 0.02), Vector3.UP)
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

## 按"头 + 颈"部件的真实包围盒取景：不依赖相机猜位置，
## 大发型（afro/bob/bowl…）也不会被裁掉。
func _frame_from_parts(av: Dictionary) -> void:
	var parts: Array = SHAPE.build_person(av,
		{"build": float(av.get("build", 1.0)), "sex": str(av.get("sex", "neutral"))},
		{"skin": Color(0.78, 0.65, 0.55), "hair": Color(0.14, 0.12, 0.11),
		 "cloth": Color(0.3, 0.34, 0.3), "trouser": Color(0.25, 0.27, 0.28),
		 "shoe": Color(0.12, 0.12, 0.13), "trim": Color(0.5, 0.55, 0.5)})
	var lo_y := 1.0e9
	var hi_y := -1.0e9
	var half_x := 0.0
	for p in parts:
		var d: Dictionary = p
		var bn := str(d.get("bone", ""))
		if bn != "head" and bn != "neck":
			continue
		var c: Vector3 = d.get("center", Vector3.ZERO)
		var sz: Vector3 = d.get("size", Vector3.ZERO)
		lo_y = minf(lo_y, c.y - sz.y * 0.5)
		hi_y = maxf(hi_y, c.y + sz.y * 0.5)
		half_x = maxf(half_x, absf(c.x) + sz.x * 0.5)
	if hi_y < lo_y:
		return
	var cy: float = (lo_y + hi_y) * 0.5
	var ext: float = maxf(hi_y - lo_y, half_x * 2.0) * 1.28
	_cam.size = clampf(ext, 0.30, 0.80)
	_cam.position = Vector3(0.34, cy + ext * 0.06, 1.05)
	_cam.look_at(Vector3(0.0, cy, 0.02), Vector3.UP)

func _shoot(name: String, hair_id: String, hair_hex: String, hl: String) -> void:
	var av := {
		"id": "hv_" + name, "sex": "neutral", "build": 1.0,
		"culture": "zh_mainland", "age_ratio": 0.30, "build_type": "slouched",
		"hair": {"id": hair_id},
		"hair_color": {"id": "c", "color": hair_hex},
		"hair_highlight": hl,
		"clothing": {"id": "cloth_scrubs", "thickness": 0.03, "sleeves": true},
		"proportions": {"height_m": 1.72, "torso_h": 0.58, "leg_h": 0.62, "arm_h": 0.57,
			"leg_ratio": 0.38, "shoulder_mult": 1.0, "hip_mult": 1.0,
			"limb_mult": 1.0, "chest_mult": 1.0, "build": 1.0},
	}
	_rig.build_rig(av, {"fatigue": 8, "wellness": 88, "sick": false,
		"injured": false, "anger": 8}, "idle", 0.020)
	# 必须先推进一帧：骨架的 global transform 在 build 当帧还没更新，
	# 直接读 head 位置会算错，第一张图就会偏出画面。
	await process_frame
	_frame_from_parts(av)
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
	# 只取头部区域：相机中心对准 Y≈1.545，视野 0.40m → 头部约在中央 55%
	var side := mini(w, h)
	var src := img.get_region(Rect2i(
		Vector2i((w - side) / 2, (h - side) / 2), Vector2i(side, side)))
	if src.get_format() != Image.FORMAT_RGBA8:
		src.convert(Image.FORMAT_RGBA8)
	src.resize(360, 360, Image.INTERPOLATE_NEAREST)
	var canvas := Image.create(360, 360, false, Image.FORMAT_RGBA8)
	canvas.fill(bg)
	canvas.blit_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i.ZERO)
	return canvas