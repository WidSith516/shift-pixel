extends SceneTree
## 资产图鉴渲染：每件资产 4 个角度（正面/45度/侧面/俯视），输出 PNG。
## 与实机用同一套 voxel_asset_library，保证图鉴与实机一致。
const LIB = preload("res://voxel_asset_library.gd")
const VD = preload("res://voxel_detail.gd")

const W := 520
const H := 520
const ANGLES := [
	{"name": "front", "yaw": 0.0, "pitch": 0.16},
	{"name": "iso", "yaw": 0.72, "pitch": 0.42},
	{"name": "side", "yaw": 1.57, "pitch": 0.18},
	{"name": "top", "yaw": 0.35, "pitch": 1.05},
]

## 资产清单：名称 / 生成函数 / 尺寸
func _assets() -> Array:
	return [
		{"id": "bed", "label": "床", "parts": LIB.bed(2.0, 1.0, 11, 0.42), "span": Vector3(2.1, 1.05, 1.15)},
		{"id": "desk", "label": "桌", "parts": LIB.desk(1.2, 0.6, 0.75, 12, 0.35), "span": Vector3(1.3, 0.85, 0.7)},
		{"id": "shelf", "label": "架", "parts": LIB.shelf(1.0, 0.35, 1.8, 13, 0.3), "span": Vector3(1.1, 1.9, 0.45)},
		{"id": "counter", "label": "台", "parts": LIB.counter(1.6, 0.6, 0.95, 14, 0.45), "span": Vector3(1.7, 1.1, 0.7)},
		{"id": "storage", "label": "柜", "parts": LIB.storage(0.9, 0.5, 1.6, 15, 0.4), "span": Vector3(1.0, 1.7, 0.6)},
		{"id": "bench", "label": "凳", "parts": LIB.bench(1.2, 0.35, 0.45, 16, 0.5), "span": Vector3(1.3, 0.55, 0.45)},
		{"id": "table", "label": "几", "parts": LIB.table(0.9, 0.9, 0.72, 17, 0.4), "span": Vector3(1.0, 0.85, 1.0)},
		{"id": "door_frame", "label": "门框", "parts": LIB.door_frame(1.0, 2.1, 0.12, 21, 0.45), "span": Vector3(1.5, 2.3, 0.4)},
		{"id": "window_frame", "label": "窗", "parts": LIB.window_frame(1.4, 1.2, 0.10, 22, 0.4), "span": Vector3(1.6, 1.4, 0.3)},
		{"id": "stair_flight", "label": "楼梯", "parts": LIB.stair_flight(8, 2.0, 0.18, 0.28, 23, 0.55), "span": Vector3(2.1, 2.0, 2.6)},
		{"id": "ceiling_lamp", "label": "吊灯", "parts": LIB.ceiling_lamp(24, 0.25), "span": Vector3(0.6, 0.5, 0.6)},
		{"id": "pipe_run", "label": "管道", "parts": LIB.pipe_run(2.4, 25, 0.4), "span": Vector3(2.5, 0.4, 0.3)},
		{"id": "vent", "label": "通风口", "parts": LIB.vent(0.6, 0.35, 26), "span": Vector3(0.7, 0.5, 0.2)},
		{"id": "bucket", "label": "水桶", "parts": LIB.bucket(31, 0.5), "span": Vector3(0.45, 0.5, 0.45)},
		{"id": "crate", "label": "木箱", "parts": LIB.crate(32, 0.45), "span": Vector3(0.55, 0.55, 0.55)},
		{"id": "laundry", "label": "衣物堆", "parts": LIB.laundry(33, 0.6), "span": Vector3(0.45, 0.35, 0.4)},
		{"id": "paper_stack", "label": "纸堆", "parts": LIB.paper_stack(34, 0.3), "span": Vector3(0.5, 0.2, 0.55)},
		{"id": "toolbox", "label": "工具箱", "parts": LIB.toolbox(35, 0.5), "span": Vector3(0.45, 0.35, 0.35)},
		{"id": "cup", "label": "水杯", "parts": LIB.cup(36, 0.4), "span": Vector3(0.2, 0.2, 0.2)},
	]

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		print("ASSETRENDER skipped: headless")
		quit(0)
		return
	for asset in _assets():
		for angle in ANGLES:
			await _render(asset, angle)
	print("ASSETRENDER done")
	quit(0)

func _render(asset: Dictionary, angle: Dictionary) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(W, H)
	vp.own_world_3d = true
	vp.transparent_bg = false
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)

	var holder := Node3D.new()
	vp.add_child(holder)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("101a20")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("a4b8bc")
	e.ambient_light_energy = 0.95
	env.environment = e
	holder.add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, -38, 0)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	holder.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-14, 150, 0)
	fill.light_color = Color("8fa8b4")
	fill.light_energy = 0.4
	holder.add_child(fill)

	# 逐块建体素
	var mesh_cache := {}
	for p in asset.parts:
		var mi := MeshInstance3D.new()
		var size: Vector3 = p.size
		var key := "%.3f_%.3f_%.3f" % [size.x, size.y, size.z]
		var mesh: BoxMesh
		if mesh_cache.has(key):
			mesh = mesh_cache[key]
		else:
			mesh = BoxMesh.new()
			mesh.size = size
			mesh_cache[key] = mesh
		mi.mesh = mesh
		var mat: StandardMaterial3D = VD.make_material(_family_to_vd(str(p.family)), float(p.wear), 0)
		mi.material_override = mat
		mi.position = p.center
		holder.add_child(mi)

	# 地面
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(4.5, 4.5)
	floor_mi.mesh = pm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color("16242c")
	floor_mi.material_override = fmat
	floor_mi.position = Vector3(0, -0.004, 0)
	holder.add_child(floor_mi)

	var span: Vector3 = asset.span
	var target_y := span.y * 0.42
	var radius := maxf(span.x, maxf(span.y, span.z)) * 0.72
	var yaw: float = float(angle.yaw)
	var pitch: float = float(angle.pitch)
	var dist: float = radius / tan(deg_to_rad(17.0)) + 0.35
	var cam := Camera3D.new()
	cam.fov = 34.0
	holder.add_child(cam)
	var horiz := dist * cos(pitch)
	cam.position = Vector3(sin(yaw) * horiz, target_y + dist * sin(pitch) + 0.06, cos(yaw) * horiz)
	cam.look_at(Vector3(0, target_y, 0), Vector3.UP)

	for i in range(5):
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = vp.get_texture().get_image()
	var png := img.save_png_to_buffer()
	var tag := "%s_%s" % [str(asset.id), str(angle.name)]
	print("ASSET_PNG %s %d" % [tag, png.size()])
	print("PAYLOAD " + tag + " " + Marshalls.raw_to_base64(png))
	vp.queue_free()
	await process_frame

func _family_to_vd(fam: String) -> String:
	match fam:
		"wood": return "finish"
		"metal": return "metal"
		"painted": return "metal"
		"cloth": return "finish"
		"paper": return "finish"
		"plastic": return "metal"
		"concrete": return "structure"
	return "structure"