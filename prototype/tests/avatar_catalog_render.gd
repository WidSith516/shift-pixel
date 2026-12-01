extends SceneTree
## avatar_catalog_render — 渲染全部 JSON 化的发型与服装资产（图鉴）。
## 每个资产一张独立截图：同一个基础角色只换发型 / 只换服装，方便横向比较。
## 实现要点：用**独立 SubViewport（own_world_3d）**渲染，避免与主场景相机互相抢占；
## 取图必须等 RenderingServer.frame_post_draw，否则拿到的是未绘制的黑图。

const AVATAR = preload("res://voxel_avatar.gd")
const SHAPE = preload("res://body_shape.gd")
const PARTS_PATH := "res://data/avatar/parts.json"
const VIEW := Vector2i(760, 980)

var _root: Window
var _vp: SubViewport
var _cam: Camera3D
var _rig
var _out: Array = []

func _initialize() -> void:
	_root = get_root()
	_build_stage()
	var parts: Dictionary = _load_parts()
	var hairs: Array = parts.get("hair", [])
	var cloths: Array = parts.get("clothing", [])
	for h in hairs:
		await _shoot("hair__" + str((h as Dictionary).get("id", "")), {"hair": h})
	for c in cloths:
		await _shoot("cloth__" + str((c as Dictionary).get("id", "")), {"clothing": c})
	# 性别对照：同一发型/服装，只改 sex 与骨架比例，用来看差异是否真的可读
	for sx in ["male", "female"]:
		await _shoot("sex__" + sx, {"sex": sx})
	# 体型原型对照：同一发型/服装，只换 build_type
	for bt in SHAPE.BODY_ARCHETYPES.keys():
		await _shoot("build__" + str(bt), {"build_type": bt})
	# 脸型对照：同一体型，只换 face_shape
	for fsid in SHAPE.FACE_SHAPES.keys():
		await _shoot("face__" + str(fsid), {"face_shape": fsid})
	# 挑染对照：四种挑染样式
	for hs in ["streak", "tips", "two_tone", "whole"]:
		await _shoot("hl__" + hs, {"hair_highlight": hs, "hair": {"id": "hair_crew_fade"}})
	# 眼睛与眉型对照：同一张脸只换眼型 / 眉型
	for eid in SHAPE.EYE_STYLES.keys():
		await _shoot("eye__" + str(eid), {"eye_style": eid})
	for bid in SHAPE.BROW_STYLES.keys():
		await _shoot("brow__" + str(bid), {"brow_style": bid})
	print("CATALOG done | hairs=%d cloths=%d total=%d" % [hairs.size(), cloths.size(), _out.size()])
	quit(0)

func _load_parts() -> Dictionary:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(PARTS_PATH))
	return parsed if parsed is Dictionary else {}

func _build_stage() -> void:
	# 直接挂主窗口：本脚本里 SubViewport 取不到有效图像（实测恒为纯色）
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

func _base_avatar() -> Dictionary:
	return {"sex": "neutral", "build": 1.0,
		"hair": {"id": "hair_crop", "label": "短寸", "shape": "crop"},
		"hair_color": {"id": "c", "color": "241f1c"},
		"clothing": {"id": "cloth_coverall", "label": "连体工装", "shade": "work_a",
			"thickness": 0.03, "sleeves": true},
		"proportions": {"height_m": 1.72, "torso_h": 0.58, "leg_h": 0.62, "arm_h": 0.57,
			"leg_ratio": 0.38, "shoulder_mult": 1.0, "hip_mult": 1.0,
			"limb_mult": 1.0, "chest_mult": 1.0, "build": 1.0}}

func _shoot(name: String, override: Dictionary) -> void:
	var av: Dictionary = _base_avatar()
	for k in override:
		var v = override[k]
		# 覆盖值可能是字典（发型/服装条目）或标量（性别），两种都要支持
		av[str(k)] = (v as Dictionary).duplicate(true) if v is Dictionary else v
	var hid := str((av.get("hair", {}) as Dictionary).get("id", ""))
	var palette := [Color("241f1c"), Color("4a3526"), Color("7a5a3a"),
		Color("2b2b33"), Color("8d8578"), Color("5a4632")]
	av["hair_color"] = {"id": "c", "color": palette[absi(hid.hash()) % palette.size()].to_html(false)}
	_rig.build_rig(av, {"fatigue": 20, "wellness": 80, "sick": false,
		"injured": false, "anger": 15}, "idle", 0.020)
	for i in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = _root.get_texture().get_image()
	img = _crop_subject(img)
	_out.append(name)
	print("PAYLOAD %s %s" % [name, Marshalls.raw_to_base64(img.save_png_to_buffer())])

## 把渲染结果裁到"非背景"的包围盒，再居中放到固定画布上。
## 这样不依赖相机是否正好对准人物（不同设备/拉伸模式下取景会漂）。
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
	var pad := 16
	var sub := img.get_region(Rect2i(
		Vector2i(maxi(0, lo.x - pad), maxi(0, lo.y - pad)),
		Vector2i(mini(w, hi.x + pad) - maxi(0, lo.x - pad),
			mini(h, hi.y + pad) - maxi(0, lo.y - pad))))
	# 统一转 RGBA8 再贴，否则 blit_rect 会在格式不一致时静默失败（画布只剩底色）
	if sub.get_format() != Image.FORMAT_RGBA8:
		sub.convert(Image.FORMAT_RGBA8)
	# 放大到画布高度（保持长宽比，最近邻避免体素边缘发糊）
	var target_h := 940
	var scale := float(target_h) / maxf(1.0, float(sub.get_height()))
	if scale > 1.0:
		sub.resize(maxi(1, int(sub.get_width() * scale)), target_h,
			Image.INTERPOLATE_NEAREST)
	var canvas := Image.create(760, 980, false, Image.FORMAT_RGBA8)
	canvas.fill(bg)
	var dst := Vector2i(maxi(0, (760 - sub.get_width()) / 2),
		maxi(0, (980 - sub.get_height()) / 2))
	canvas.blit_rect(sub, Rect2i(Vector2i.ZERO, sub.get_size()), dst)
	return canvas