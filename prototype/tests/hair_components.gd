extends SceneTree
## hair_components — 分件验收：
##   slot__<槽位>__<型编号>  每个槽位的所有型各一张（型表）
##   explode__<槽位>         同一预设拆成五个分件分别渲染（拆解图）

const AVATAR = preload("res://voxel_avatar.gd")
const SHAPE = preload("res://body_shape.gd")
const HAIRGEN = preload("res://avatar_hair.gd")

const BASE := "hair_side_part_long"

var _root: Window
var _cam: Camera3D
var _rig
var _out: Array = []

func _initialize() -> void:
	_root = get_root()
	_build_stage()
	# 型表：每个槽位枚举所有型
	var tables := {
		"cap": HAIRGEN.CAP_TYPES,
		"fringe": HAIRGEN.FRINGE_TYPES,
		"side": HAIRGEN.SIDE_TYPES,
		"back": HAIRGEN.BACK_TYPES,
		"tail": HAIRGEN.TAIL_TYPES,
		"accessory": HAIRGEN.ACCESSORY_TYPES,
	}
	for slot in tables:
		var keys: Array = (tables[slot] as Dictionary).keys()
		keys.sort()
		for k in keys:
			await _shoot("slot__%s__%s" % [slot, str(k)], str(slot), str(k), false)
	# 拆解图：只渲染单一槽位
	for slot2 in ["cap", "fringe", "side", "back", "tail"]:
		await _shoot("explode__" + slot2, str(slot2), "", true)
	await _shoot("explode__all", "", "", true)
	print("COMPONENTS done | shots=%d" % _out.size())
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
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.current = true
	world.add_child(_cam)
	_rig = AVATAR.new()
	world.add_child(_rig)

func _avatar() -> Dictionary:
	return {"id": "cmp_" + BASE, "sex": "neutral", "build": 1.0,
		"culture": "zh_mainland", "age_ratio": 0.30, "build_type": "slouched",
		"hair": {"id": BASE}, "hair_color": {"id": "c", "color": "8a8a8a"},
		"hair_highlight": "none",
		"clothing": {"id": "cloth_scrubs", "thickness": 0.03, "sleeves": true},
		"proportions": {"height_m": 1.72, "torso_h": 0.58, "leg_h": 0.62, "arm_h": 0.57,
			"leg_ratio": 0.38, "shoulder_mult": 1.0, "hip_mult": 1.0,
			"limb_mult": 1.0, "chest_mult": 1.0, "build": 1.0}}

## 只拼「头皮 + 顶盖 + 被测槽位」：型表才能看清差异；
## 拆解图则只给该槽位本身。
func _parts_for(slot: String, type_id: String, exploded: bool) -> Array:
	var hair: Array = []
	if exploded:
		if slot == "":
			# 整套拼接
			hair = HAIRGEN.build(BASE)
		else:
			hair = HAIRGEN.build_slot(BASE, slot,
				{slot: type_id} if type_id != "" else {})
	else:
		# 顶盖作为共同底座
		hair.append_array(HAIRGEN.build_slot(BASE, "cap", {}))
		if slot != "" and slot != "cap":
			hair.append_array(HAIRGEN.build_slot(BASE, slot,
				{slot: type_id} if type_id != "" else {}))
		elif slot == "cap" and type_id != "":
			hair = HAIRGEN.build_slot(BASE, "cap", {"cap": type_id})
	var parts: Array = []
	var tokens := {"hair": Color(0.55, 0.55, 0.55), "hair_dark": Color(0.44, 0.44, 0.44),
		"hair_light": Color(0.66, 0.66, 0.66), "trim": Color(0.85, 0.52, 0.28),
		"skin": Color(0.78, 0.65, 0.55), "cloth": Color(0.3, 0.34, 0.3)}
	for b in hair:
		var d: Dictionary = b
		var prt: Dictionary = {"bone": "head",
			"center": Vector3(float(d.get("dx", 0.0)),
				SHAPE.Y_HEAD_BOTTOM + float(d.get("dy", 0.0)), float(d.get("dz", 0.0))),
			"size": Vector3(maxf(0.006, float(d.get("sx", 0.02))),
				maxf(0.006, float(d.get("sy", 0.02))),
				maxf(0.006, float(d.get("sz", 0.02)))),
			"color": tokens.get(str(d.get("token", "hair")), Color.GRAY),
			"slot": "hair"}
		var rt: Vector3 = d.get("rot", Vector3.ZERO)
		if rt != Vector3.ZERO:
			prt["rot"] = rt
		parts.append(prt)
	# 头皮作为参照（永远显示，避免看到"悬空的头发"）
	var pal := {"skin": Color(0.78, 0.65, 0.55), "hair": Color(0.55, 0.55, 0.55),
		"cloth": Color(0.3, 0.34, 0.3), "trouser": Color(0.25, 0.27, 0.28),
		"shoe": Color(0.12, 0.12, 0.13), "trim": Color(0.85, 0.52, 0.28)}
	var full: Array = SHAPE.build_person(_avatar(), {"build": 1.0, "sex": "neutral"}, pal)
	var keep: Array = []
	for q in full:
		var dq: Dictionary = q
		if str(dq.get("bone", "")) == "head" \
				and not str(dq.get("slot", "")).begins_with("hair"):
			keep.append(dq)
	return keep + parts

func _shoot(name: String, slot: String, type_id: String, exploded: bool) -> void:
	var parts := _parts_for(slot, type_id, exploded)
	_rig.build_parts(parts, 0.020)
	await process_frame
	# 后发与尾巴必须从背后看，否则整张表都是同一张正面
	var yaw := 20.0
	if slot == "tail":
		yaw = 128.0
	elif slot == "back":
		yaw = 150.0
	(_rig as Node3D).rotation.y = deg_to_rad(yaw)
	_frame(parts)
	for i in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = _root.get_texture().get_image()
	img = _crop(img)
	_out.append(name)
	print("PAYLOAD %s %s" % [name, Marshalls.raw_to_base64(img.save_png_to_buffer())])

func _frame(parts: Array) -> void:
	var lo := 1.0e9
	var hi := -1.0e9
	var half_x := 0.0
	for p in parts:
		var d: Dictionary = p
		if str(d.get("bone", "")) != "head":
			continue
		var c: Vector3 = d.get("center", Vector3.ZERO)
		var sz: Vector3 = d.get("size", Vector3.ZERO)
		lo = minf(lo, c.y - sz.y * 0.5)
		hi = maxf(hi, c.y + sz.y * 0.5)
		half_x = maxf(half_x, absf(c.x) + sz.x * 0.5)
	if hi < lo:
		return
	var ext: float = maxf(hi - lo, half_x * 2.0) * 1.25
	_cam.size = clampf(ext * 1.18, 0.26, 2.30)
	var cy: float = hi + 0.015 - _cam.size * 0.5
	_cam.position = Vector3(0.34, cy, 1.05)
	_cam.look_at(Vector3(0.0, cy, 0.0), Vector3.UP)

func _crop(img: Image) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	var side := mini(w, h)
	var src := img.get_region(Rect2i(
		Vector2i((w - side) / 2, (h - side) / 2), Vector2i(side, side)))
	if src.get_format() != Image.FORMAT_RGBA8:
		src.convert(Image.FORMAT_RGBA8)
	src.resize(360, 360, Image.INTERPOLATE_NEAREST)
	var canvas := Image.create(360, 360, false, Image.FORMAT_RGBA8)
	canvas.fill(Color("161d24"))
	canvas.blit_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i.ZERO)
	return canvas