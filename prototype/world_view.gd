extends SubViewportContainer

# Architectural voxel style, not image-to-voxel conversion or destructible terrain.
# Shared bevel mesh + material-batched MultiMesh. Gameplay only supplies snapshots.
const GEOMETRY = preload("res://voxel_geometry.gd")
const MATERIALS = preload("res://material_library.gd")
const CHUNK = preload("res://voxel_chunk.gd")
var viewport: SubViewport
var world_root: Node3D
var camera: Camera3D
var model_root: Node3D
var environment: Environment
var chunk
var mesh_template: ArrayMesh
var material_library
var material_table: Dictionary
var angle: float = -0.52
var elevation: float = 0.95
var distance: float = 23.0
var target = Vector3(0,0.0,0.5)
var dragging = false
var snapshot: Dictionary = {}
var labels: Array = []
var zone_positions = [Vector3(-5.5,0,-3.1),Vector3(0,0,-3.1),Vector3(5.5,0,-3.1),Vector3(-5.5,0,3.1),Vector3(0,0,3.1),Vector3(5.5,0,3.1)]
## PCG 建筑适配器（pcg_habitat.gd，duck-typed 避免循环引用：
## pcg_habitat → room_graph_generator_v4 → building_room_graph 一侧可能再依赖场景脚本）。
var habitat = null
## 分层预览：只渲染当前层（0=全部）；屋顶默认只保留女儿墙与剖切后的屋面
var preview_floor := 1
var roof_full := true

func attach_habitat(h) -> void:
	habitat = h
## 人物色调。原来只有 6 个，8 人局会在第 7 个人身上越界崩掉
## （live_world._spawn_people 直接 region_tints[i]）。
## 现在按需扩展：超出的部分用色相旋转生成，保证任意人数都有独特色。
var region_tints = [Color("a3bcba"),Color("ccba97"),Color("96afbc"),Color("b6a8bd"),Color("b49e9b"),Color("a5b7a3")]

func tint_for(index:int) -> Color:
	while region_tints.size() <= index:
		var n:int = region_tints.size()
		var base:Color = region_tints[n % 6]
		var h := fposmod(base.h + 0.137 * float(n), 1.0)
		region_tints.append(Color.from_hsv(h, clampf(base.s * 0.92, 0.05, 0.6), clampf(base.v * 0.98, 0.2, 0.95)))
	return region_tints[index]
var show_labels := true
var presentation := "base"
var quality := true
var selected_zone := -1
# 每层一个 chunk：几何按 Y 归层，才能对单层设透明度/隐藏
var floor_chunks: Dictionary = {}
var floor_nodes: Dictionary = {}
var floor_view_mode := "focus_floor"
var focus_floor := 1
var floor_h_cached := 3.6
var environment_state: Dictionary = {}
var environment_palette := {"calm":Color("9fbeb0"),"strained":Color("d8ae70"),"fault":Color("d97e72")}

func _ready() -> void:
	stretch = true
	custom_minimum_size = Vector2(460,290)
	mouse_filter = Control.MOUSE_FILTER_STOP
	viewport = SubViewport.new()
	viewport.size = Vector2i(1100,680)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	add_child(viewport)
	world_root = Node3D.new()
	viewport.add_child(world_root)
	material_library = MATERIALS.new()
	material_table = material_library.make()
	mesh_template = GEOMETRY.create(0.022)
	_setup_environment()
	_setup_lighting()
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.near = 0.1
	camera.far = 100.0
	world_root.add_child(camera)
	_update_camera()
	if not snapshot.is_empty():
		refresh(snapshot)

func _setup_environment() -> void:
	var env_node = WorldEnvironment.new()
	environment = Environment.new()
	var sky = Sky.new()
	var sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("394d60")
	sky_mat.sky_horizon_color = Color("9da9a7")
	sky_mat.ground_bottom_color = Color("1d252c")
	sky_mat.ground_horizon_color = Color("7f8c8b")
	sky.sky_material = sky_mat
	environment.sky = sky
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("16202a")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	# 室内要"住得进人"：环境光提亮、偏暖（原来 0.28 冷色 → 像地牢）
	environment.ambient_light_color = Color("b8ab98")
	environment.ambient_light_energy = 0.62
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.06
	environment.fog_enabled = true
	environment.fog_light_color = Color("2a333a")
	environment.fog_light_energy = 0.18
	environment.fog_density = 0.0007
	environment.ssao_enabled = RenderingServer.get_current_rendering_method() == "forward_plus"
	environment.ssao_intensity = 0.55
	environment.ssao_radius = 1.5
	environment.glow_enabled = true
	environment.glow_intensity = 0.25
	environment.glow_bloom = 0.025
	env_node.environment = environment
	world_root.add_child(env_node)

func _setup_lighting() -> void:
	var key = DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-58,-34,0)
	key.light_color = Color("ffe9c8")
	key.light_energy = 1.25
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 60.0
	key.shadow_bias = 0.03
	key.shadow_opacity = 0.75
	world_root.add_child(key)
	var fill = DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-25,145,0)
	fill.light_color = Color("ffd9b0")
	fill.light_energy = 0.32
	world_root.add_child(fill)
	var rim = DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-18, 260, 0)
	rim.light_color = Color("e8f0ff")
	rim.light_energy = 0.18
	world_root.add_child(rim)

func apply_environment_state(data: Dictionary) -> void:
	var summary: Dictionary = data.get("environment_summary", {})
	if summary.is_empty():
		var pollution := int(data.get("pollution", 0))
		var reliability := int(data.get("reliability", 100))
		summary = {"pollution":pollution,"reliability":reliability,"facility_fault":reliability < 30,
			"has_locked_rooms":not (data.get("locked_rooms", {}) as Dictionary).is_empty()}
	environment_state = summary.duplicate(true)
	var pollution := int(summary.get("pollution", data.get("pollution", 0)))
	var reliability := int(summary.get("reliability", data.get("reliability", 100)))
	var fault := bool(summary.get("facility_fault", reliability < 30))
	var strained := pollution >= 30 or reliability < 60 or bool(summary.get("has_locked_rooms", false))
	var tone: Color = environment_palette.fault if fault else (environment_palette.strained if strained else environment_palette.calm)
	if environment != null:
		environment.background_color = Color("241b20") if fault else (Color("1d2428") if strained else Color("16202a"))
		environment.fog_light_color = tone.darkened(0.45)
		environment.fog_density = 0.0018 if fault else (0.0011 if strained else 0.0007)
		environment.tonemap_exposure = 0.92 if fault else (0.99 if strained else 1.06)
		environment.glow_intensity = 0.38 if fault else (0.30 if strained else 0.25)
	if world_root != null:
		for child in world_root.get_children():
			if child is DirectionalLight3D:
				(child as DirectionalLight3D).light_color = tone.lightened(0.15)
				(child as DirectionalLight3D).light_energy = 0.22 if fault else (0.29 if strained else 0.42)

func refresh(data: Dictionary) -> void:
	snapshot = data.duplicate(true)
	apply_environment_state(data)
	if camera == null:
		return
	if model_root:
		world_root.remove_child(model_root)
		model_root.queue_free()
	labels.clear()
	model_root = Node3D.new()
	world_root.add_child(model_root)
	floor_chunks.clear()
	floor_nodes.clear()
	# 每层一个容器，挂各自的 chunk
	for fi in range(4):
		var fnode := Node3D.new()
		fnode.name = "floor_%d" % (fi + 1)
		fnode.visible = true
		model_root.add_child(fnode)
		floor_nodes[fi] = fnode
		var c = CHUNK.new()
		c.configure(mesh_template, material_table)
		fnode.add_child(c)
		floor_chunks[fi] = c
	chunk = floor_chunks[0]
	if presentation == "materials":
		_build_material_lab()
	elif habitat != null and habitat.ready_ok and habitat.organic:
		_build_pcg_cells(data)
	elif habitat != null and habitat.ready_ok:
		_build_pcg(data)
	else:
		_build_base(data)
	for fi2 in floor_chunks:
		(floor_chunks[fi2] as Object).call("commit")
	chunk = floor_chunks[0]
	apply_floor_view()
	set_labels(show_labels)

## 按 Y 归层：0 = 地面层，1 = 二层……
func _floor_of_y(y: float) -> int:
	var fh: float = maxf(1.0, floor_h_cached)
	var fi: int = int(floorf(maxf(0.0, y + 0.6) / fh))
	return clampi(fi, 0, 3)


func _chunk_at(y: float):
	var fi: int = _floor_of_y(y)
	if not floor_chunks.has(fi):
		return chunk
	return floor_chunks[fi]



## 分层可见：按对齐结论实现四种模式
##   all          全部可见、无遮挡
##   focus_room   当前层不透明，其余层半透明
##   focus_floor  上方层隐藏，下方层透明
##   top_down     只显示当前层
func set_floor_view(mode: String, floor_index: int = 1) -> void:
	floor_view_mode = mode
	focus_floor = clampi(floor_index, 1, 4)
	apply_floor_view()


func apply_floor_view() -> void:
	for fi in floor_nodes:
		var node: Node3D = floor_nodes[fi]
		var layer: int = int(fi) + 1
		var show := true
		var alpha := 1.0
		match floor_view_mode:
			"all":
				show = true
				alpha = 1.0
			"focus_room":
				show = true
				alpha = 1.0 if layer == focus_floor else 0.30
			"focus_floor":
				if layer > focus_floor:
					show = false
				elif layer < focus_floor:
					show = true
					alpha = 0.28
				else:
					alpha = 1.0
			"top_down":
				show = layer == focus_floor
				alpha = 1.0
			_:
				show = true
		node.visible = show
		_apply_floor_alpha(node, alpha)


## 逐材质设透明度：透明度 1.0 时关掉 transparent，避免不必要的排序开销
func _apply_floor_alpha(node: Node3D, alpha: float) -> void:
	for child in node.get_children():
		var mi := child as MeshInstance3D
		if mi == null:
			continue
		var mat := mi.material_override as StandardMaterial3D
		if mat == null:
			continue
		if alpha >= 0.999:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		else:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_color.a = alpha
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _box(pos: Vector3, size_value: Vector3, key: String, tint: Color = Color.WHITE) -> void:
	_chunk_at(pos.y).add_voxel(pos,size_value,key,tint)

func _box_rot(pos: Vector3, size_value: Vector3, yaw: float, key: String,
		tint: Color = Color.WHITE) -> void:
	_chunk_at(pos.y).add_voxel_rot(pos, size_value, yaw, key, tint)

func _label(text_value: String, pos: Vector3, color: Color, font_size: int = 28) -> void:
	var node = Label3D.new()
	node.text = text_value
	node.position = pos
	node.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	node.font_size = font_size
	node.pixel_size = 0.008
	node.modulate = color
	node.outline_size = 5
	node.outline_modulate = Color("101820")
	model_root.add_child(node)
	labels.append(node)

func _build_base(data: Dictionary) -> void:
	_box(Vector3(0,-0.65,0),Vector3(18.5,0.65,13.3),"concrete",Color("8a989c"))
	_box(Vector3(0,-0.29,0),Vector3(18.0,0.12,12.8),"floor",Color("bdc9c1"))
	# A real circulation spine, not six unconnected toy trays.
	_box(Vector3(0,-0.19,0),Vector3(17.5,0.12,0.9),"rubber",Color("8d9b9a"))
	for x in range(-17,18):
		_box(Vector3(x*0.5,-0.11,-0.38),Vector3(0.3,0.025,0.045),"paper",Color("a9bbac"))
	for i in range(6):
		_build_room(i,zone_positions[i],data)
	_build_residents(data)
	_build_locked_facility()

func _build_room(i: int, c: Vector3, data: Dictionary) -> void:
	var tint: Color = tint_for(i)
	_box(c+Vector3(0,-0.2,0),Vector3(5.0,0.16,4.8),"floor",tint.lightened(0.12))
	# Cutaway room shells share the pathfinding doors: upper rooms open south,
	# lower rooms open north onto a walkable spine; visible door gaps are not sealed.
	if i<3:
		_box(c+Vector3(0,1.0,-2.3),Vector3(5.0,2.4,0.22),"wall",Color("d7dbce"))
		_box(c+Vector3(0,0.22,-2.15),Vector3(4.9,0.8,0.07),"paint",tint)
		_box(c+Vector3(0,-0.02,-2.1),Vector3(4.95,0.12,0.09),"rubber")
	else:
		for side in [-1,1]:
			_box(c+Vector3(side*1.65,1.0,-2.3),Vector3(1.7,2.4,0.22),"wall",Color("d7dbce"))
			_box(c+Vector3(side*1.65,0.22,-2.15),Vector3(1.7,0.8,0.07),"paint",tint)
	for side in [-1,1]:
		_box(c+Vector3(side*2.4,0.5,-0.45),Vector3(0.22,1.4,3.7),"wall",Color("a8b7b2"))
		_box(c+Vector3(side*1.65,0.08,2.2),Vector3(1.55,0.48,0.18),"concrete",tint)
	# Fluorescent rail and restrained functional light.
	_box(c+Vector3(0,1.8,-2.05),Vector3(2.0,0.16,0.18),"dark")
	_box(c+Vector3(0,1.74,-1.93),Vector3(1.8,0.055,0.07),"white")
	var lamp = OmniLight3D.new()
	lamp.position = c+Vector3(0,1.5,-1.2)
	lamp.light_color = Color("d9e7dc") if i != 1 else Color("f0d1a3")
	lamp.light_energy = 0.45
	lamp.omni_range = 3.4
	model_root.add_child(lamp)
	_label(["01 居住","02 配给","03 维护","04 档案","05 隔离","06 议事"][i],c+Vector3(0,2.65,-1.75),tint.lightened(0.35),28)
	match i:
		0: _residential(c)
		1: _rations(c,data)
		2: _utilities(c,data)
		3: _archive(c)
		4: _isolation(c,data)
		5: _council(c)

func _residential(c: Vector3) -> void:
	for x in [-1.3,0.8]:
		_box(c+Vector3(x,0.1,0.0),Vector3(1.3,0.18,2.2),"steel")
		for z in [-0.8,0.8]:
			_box(c+Vector3(x,0.0,z),Vector3(1.1,0.45,0.08),"dark")
		_box(c+Vector3(x,0.29,0),Vector3(1.18,0.23,2.08),"cloth",Color("8daba5"))
		_box(c+Vector3(x,0.43,0.35),Vector3(1.2,0.07,1.25),"cloth",Color("7b939c"))
		_box(c+Vector3(x,0.46,-0.75),Vector3(0.85,0.14,0.5),"cloth",Color("dee0cf"))
	_box(c+Vector3(1.6,0.55,-1.5),Vector3(0.65,1.45,0.52),"paint",Color("9fb2ad"))

func _rations(c: Vector3,data: Dictionary) -> void:
	_box(c+Vector3(0,0.53,-0.8),Vector3(3.7,0.15,1.0),"steel")
	for x in [-1.6,1.6]:
		_box(c+Vector3(x,0.1,-0.8),Vector3(0.16,0.8,0.7),"dark")
	var food = mini(int(data.get("recorded_stock",{}).get("food",0)),18)
	for n in range(food):
		_box(c+Vector3(-1.4+(n%6)*0.5,0.69+(n/6)*0.12,-0.8),Vector3(0.42,0.08,0.5),"food")
	_box(c+Vector3(1.6,0.25,1.0),Vector3(1.0,0.9,0.7),"paint",Color("c6b695"))
	_box(c+Vector3(-1.3,-0.02,1.1),Vector3(1.2,0.25,0.7),"rust")

func _utilities(c: Vector3,data: Dictionary) -> void:
	for x in [-1.25,0.65]:
		_box(c+Vector3(x,0.6,-0.7),Vector3(1.2,1.6,1.1),"paint",Color("94b4bf"))
		_box(c+Vector3(x,1.47,-0.7),Vector3(0.9,0.17,0.8),"steel")
		_box(c+Vector3(x,0.8,-0.08),Vector3(0.3,0.5,0.06),"dark")
		_box(c+Vector3(x,0.95,-0.03),Vector3(0.12,0.1,0.06),"signal" if int(data.get("reliability",70))>35 else "amber")
	for x in range(7):
		_box(c+Vector3(-1.5+x*0.5,1.7,-2.0),Vector3(0.52,0.15,0.15),"steel")
	_box(c+Vector3(0,0.1,1.25),Vector3(2.7,0.38,0.65),"dark")

func _archive(c: Vector3) -> void:
	for x in [-1.5,-0.5,0.5,1.5]:
		_box(c+Vector3(x,0.75,1.65),Vector3(0.9,1.9,0.65),"paint",Color("aab0b5"))
		for y in [0.15,0.6,1.05,1.5]:
			_box(c+Vector3(x,y,1.25),Vector3(0.76,0.3,0.12),"paint",Color("bbc0b7"))
			_box(c+Vector3(x,y,1.17),Vector3(0.22,0.055,0.025),"dark")
	_box(c+Vector3(0,0.6,0.15),Vector3(2.8,0.15,1.2),"paint",Color("a9b5b2"))
	for x in [-1.2,1.2]:
		_box(c+Vector3(x,0.14,0.15),Vector3(0.12,0.8,0.8),"steel")
	_box(c+Vector3(-0.45,0.9,0.35),Vector3(0.8,0.5,0.12),"dark")
	_box(c+Vector3(-0.45,0.9,0.43),Vector3(0.65,0.36,0.02),"signal")
	_box(c+Vector3(0.7,0.73,0.3),Vector3(0.55,0.08,0.7),"paper")

func _isolation(c: Vector3,data: Dictionary) -> void:
	_box(c+Vector3(-1.1,0.16,-0.45),Vector3(1.2,0.5,2.2),"paint",Color("a6a9a1"))
	_box(c+Vector3(-1.1,0.44,-0.45),Vector3(1.1,0.13,2.0),"cloth",Color("c8c7b6"))
	for z in range(-4,5):
		if z>=-3 and z<=-2: continue # walkable, visible review-gate opening
		_box(c+Vector3(0.45,0.8,z*0.42),Vector3(0.055,1.9,0.055),"steel")
	_box(c+Vector3(0.45,1.8,0),Vector3(0.1,0.08,3.5),"dark")
	_box(c+Vector3(0.45,-0.05,0),Vector3(0.1,0.08,3.5),"dark")
	_box(c+Vector3(1.45,0.65,-1.6),Vector3(0.9,1.1,0.18),"paper")
	_box(c+Vector3(1.45,1.48,-1.62),Vector3(0.2,0.1,0.08),"amber" if not data.get("isolation",{}).is_empty() else "signal")

func _council(c: Vector3) -> void:
	_box(c+Vector3(0,0.52,1.35),Vector3(2.9,0.13,1.2),"paint",Color("a2b39e"))
	for x in [-1.15,1.15]:
		_box(c+Vector3(x,0.12,1.35),Vector3(0.17,0.7,0.9),"steel")
	for x in [-0.9,0.9]:
		for z in [1.85,2.1]:
			_box(c+Vector3(x,0.1,z),Vector3(0.65,0.48,0.5),"cloth",Color("abb5a6"))
	_box(c+Vector3(1.5,1.0,-1.95),Vector3(0.45,0.7,0.18),"dark")
	_box(c+Vector3(1.5,1.0,-1.83),Vector3(0.15,0.3,0.06),"signal")

func _build_locked_facility() -> void:
	_box(Vector3(0,0.4,7.5),Vector3(6.0,2.0,1.2),"dark")
	for x in [-2.7,-2.1,2.1,2.7]:
		_box(Vector3(x,0.4,6.85),Vector3(0.3,2.1,0.18),"concrete")
	_box(Vector3(0,0.4,6.84),Vector3(2.9,1.7,0.12),"steel",Color("727e85"))
	_box(Vector3(0,0.4,6.74),Vector3(0.06,1.7,0.04),"rubber")
	_box(Vector3(0,1.5,6.8),Vector3(1.2,0.08,0.08),"amber")
	_label("处理设施 / 未授权访问",Vector3(0,2.3,7.3),Color("ceb493"),26)

func _build_residents(_data: Dictionary) -> void:
	# Residents are separate, selectable animated scene actors managed by EcologyRuntime.
	pass

# ───────────────────────── PCG 自由生长建筑（room-graph-v4） ─────────────────────────
## 数据驱动：地板/门洞墙/楼梯/家具全部来自 manifest，真实两层堆叠。
## 剪影是"有机聚落"而不是方格分区——这正是用户要求的自由布局接入。
func _build_pcg(_data: Dictionary) -> void:
	var h = habitat
	var VALV = preload("res://building_room_graph.gd")
	var asr = VALV.new()
	var floor_h: float = float(h.FLOOR_H)
	floor_h_cached = floor_h
	var wall_h: float = float(h.wall_height())
	# 地面：盖住所有真实房间
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for r in h.manifest.get("rooms", []):
		var rr: Rect2 = asr.as_rect((r as Dictionary).get("rect", []))
		lo = Vector2(minf(lo.x, rr.position.x), minf(lo.y, rr.position.y))
		hi = Vector2(maxf(hi.x, rr.end.x), maxf(hi.y, rr.end.y))
	var gc := (lo + hi) * 0.5
	var gs := (hi - lo) + Vector2(6.0, 6.0)
	_box(Vector3(gc.x, -0.65, gc.y), Vector3(gs.x, 0.65, gs.y), "concrete", Color("8a989c"))
	# 每间房：地板 + 带门洞的墙
	for r in h.manifest.get("rooms", []):
		var rd: Dictionary = r
		var rect: Rect2 = asr.as_rect(rd.get("rect", []))
		var floor_i := int(rd.get("floor", 1))
		var base_y := float(floor_i - 1) * floor_h
		if floor_i == 2:
			# 支撑柱：二层悬在真实高度上，四角立柱让结构成立
			for cx in [rect.position.x + 0.3, rect.end.x - 0.3]:
				for cy in [rect.position.y + 0.3, rect.end.y - 0.3]:
					_box(Vector3(cx, base_y * 0.5, cy), Vector3(0.24, base_y, 0.24),
						"concrete", Color("7c8a8e"))
		var zone_i: int = int(h._zone_for_archetype(str(rd.get("archetype", "")), floor_i))
		var tint: Color = tint_for(zone_i)
		var c := rect.get_center()
		_box(Vector3(c.x, base_y - 0.18, c.y), Vector3(rect.size.x, 0.14, rect.size.y),
			"floor", tint.lightened(0.12))
		# 收集本房的门（真实坐标）
		for side in ["n", "s", "w", "e"]:
			var gaps: Array = []
			for d in h.manifest.get("doors", []):
				var dd: Dictionary = d
				if int(dd.get("floor", 1)) != floor_i:
					continue
				if str(dd.get("room_id", "")) != str(rd.get("id", "")) and str(dd.get("a", "")) != str(rd.get("id", "")):
					continue
				var wr: Rect2 = asr.as_rect(dd.get("wall_rect", []))
				match side:
					"n":
						if absf(wr.get_center().y - rect.position.y) < 0.35:
							gaps.append([wr.position.x, wr.end.x])
					"s":
						if absf(wr.get_center().y - rect.end.y) < 0.35:
							gaps.append([wr.position.x, wr.end.x])
					"w":
						if absf(wr.get_center().x - rect.position.x) < 0.35:
							gaps.append([wr.position.y, wr.end.y])
					"e":
						if absf(wr.get_center().x - rect.end.x) < 0.35:
							gaps.append([wr.position.y, wr.end.y])
			gaps.sort_custom(func(x, y): return float(x[0]) < float(y[0]))
			var edge_lo := 0.0
			var edge_hi := 0.0
			var along := 0.0
			match side:
				"n":
					edge_lo = rect.position.x; edge_hi = rect.end.x; along = rect.position.y
				"s":
					edge_lo = rect.position.x; edge_hi = rect.end.x; along = rect.end.y
				"w":
					edge_lo = rect.position.y; edge_hi = rect.end.y; along = rect.position.x
				"e":
					edge_lo = rect.position.y; edge_hi = rect.end.y; along = rect.end.x
			var cursor := edge_lo
			for g in gaps:
				var seg_lo := cursor
				var seg_hi := maxf(cursor, float(g[0]))
				if seg_hi - seg_lo > 0.05:
					_wall_seg(side, seg_lo, seg_hi, along, base_y, wall_h, Color("d7dbce"))
					_wainscot(side, seg_lo, seg_hi, along, base_y, rect, tint)
				# 门楣
				var lintel_lo := maxf(edge_lo, float(g[0]))
				var lintel_hi := minf(edge_hi, float(g[1]))
				if lintel_hi > lintel_lo:
					_wall_seg(side, lintel_lo, lintel_hi, along, base_y + 1.95, wall_h - 1.95, Color("d7dbce"))
					_box(Vector3(
						(lintel_lo + lintel_hi) * 0.5 if side in ["n", "s"] else along,
						base_y + 0.02,
						(lintel_lo + lintel_hi) * 0.5 if side in ["w", "e"] else along),
						Vector3(0.5, 0.04, 0.26) if side in ["n", "s"] else Vector3(0.26, 0.04, 0.5),
						"paint", tint)
				cursor = maxf(cursor, float(g[1]))
			if edge_hi - cursor > 0.05:
				_wall_seg(side, cursor, edge_hi, along, base_y, wall_h, Color("d7dbce"))
				_wainscot(side, cursor, edge_hi, along, base_y, rect, tint)
		# 顶部灯具：按房型换构型（不再是千篇一律一条灯带）
		_build_ceiling_fixture(str(rd.get("archetype", "")), rect, base_y + wall_h, tint)
		_label(str(rd.get("label", "")), Vector3(c.x, base_y + wall_h + 0.35, c.y),
			tint.lightened(0.35), 20)
	# 家具：按 kind 映射材质与高度（床有枕头件、架有分层、桌有桌面悬出…）
	for ob in h.manifest.get("obstacles", []):
		var od: Dictionary = ob
		var orr: Rect2 = asr.as_rect(od.get("rect", []))
		var ofloor := int(od.get("floor", 1))
		var oy := float(ofloor - 1) * floor_h
		var oc := orr.get_center()
		var fkind := str(od.get("kind", "crate"))
		var fh: float = float(od.get("h_m", 0.8))
		var zt: int = int(h._zone_for_archetype(
			str(h._room_by_id.get(str(od.get("room_id", "")), {}).get("archetype", "")),
			ofloor))
		var tint: Color = tint_for(zt)
		match fkind:
			"bed":
				_box(Vector3(oc.x, oy + fh * 0.5, oc.y), Vector3(orr.size.x, fh, orr.size.y),
					"cloth", tint.darkened(0.1))
			"pillow":
				_box(Vector3(oc.x, oy + fh * 0.5, oc.y), Vector3(orr.size.x, fh, orr.size.y),
					"white", Color("cfd8cf"))
			"table", "desk", "coffee":
				# 桌面悬出 + 细腿感：顶板 + 底座
				_box(Vector3(oc.x, oy + fh - 0.04, oc.y),
					Vector3(orr.size.x + 0.12, 0.08, orr.size.y + 0.12), "paper", tint.lightened(0.05))
				_box(Vector3(oc.x, oy + (fh - 0.1) * 0.5, oc.y),
					Vector3(orr.size.x * 0.7, fh - 0.1, orr.size.y * 0.7), "dark")
			"bench", "stool", "chair", "sofa":
				_box(Vector3(oc.x, oy + fh * 0.5, oc.y), Vector3(orr.size.x, fh, orr.size.y),
					"cloth", tint.darkened(0.22))
			"shelf", "rack", "locker":
				_box(Vector3(oc.x, oy + fh * 0.5, oc.y), Vector3(orr.size.x, fh, orr.size.y),
					"paper", Color("a08a68"))
				# 分层横板
				for lv in range(1, maxi(2, int(fh / 0.45))):
					_box(Vector3(oc.x, oy + 0.42 * float(lv), oc.y),
						Vector3(orr.size.x + 0.04, 0.05, orr.size.y + 0.04), "dark")
			"counter", "sink", "machine":
				_box(Vector3(oc.x, oy + fh * 0.5, oc.y), Vector3(orr.size.x, fh, orr.size.y),
					"steel", Color("b7c3c6"))
				if fkind == "sink":
					_box(Vector3(oc.x, oy + fh + 0.12, oc.y),
						Vector3(0.08, 0.26, 0.08), "steel", Color("8fa0a6"))
			"partition":
				_box(Vector3(oc.x, oy + fh * 0.5, oc.y), Vector3(orr.size.x, fh, orr.size.y),
					"wall", Color("cfd6c9"))
			"column":
				_box(Vector3(oc.x, oy + floor_h * 0.5, oc.y),
					Vector3(orr.size.x, floor_h, orr.size.y), "concrete", Color("8a989c"))
			"plant":
				_box(Vector3(oc.x, oy + 0.16, oc.y), Vector3(orr.size.x * 0.7, 0.32, orr.size.y * 0.7),
					"rust", Color("8a6f52"))
				_box(Vector3(oc.x, oy + fh * 0.62, oc.y),
					Vector3(orr.size.x * 0.9, fh * 0.7, orr.size.y * 0.9), "cloth", Color("6f9366"))
			"board", "panel":
				_box(Vector3(oc.x, oy + fh * 0.5, oc.y), Vector3(orr.size.x, fh, orr.size.y),
					"dark", Color("4d565e"))
				_box(Vector3(oc.x, oy + fh * 0.55, oc.y + (0.02 if orr.size.x > orr.size.y else 0)),
					Vector3(orr.size.x * 0.8, fh * 0.5, maxf(0.05, orr.size.y + 0.06)),
					"signal", Color("7fae9c"))
			"pedestal":
				_box(Vector3(oc.x, oy + fh * 0.5, oc.y), Vector3(orr.size.x, fh, orr.size.y),
					"wall", Color("d3d8cc"))
				_box(Vector3(oc.x, oy + fh + 0.08, oc.y), Vector3(0.22, 0.16, 0.22),
					"amber", Color("d9ac6f"))
			"crate", "bin":
				_box(Vector3(oc.x, oy + fh * 0.5, oc.y), Vector3(orr.size.x, fh, orr.size.y),
					"rust", Color("93765c"))
			"cot":
				_box(Vector3(oc.x, oy + fh * 0.5, oc.y), Vector3(orr.size.x, fh, orr.size.y),
					"steel", Color("aab6ba"))
			_:
				_box(Vector3(oc.x, oy + fh * 0.5, oc.y), Vector3(orr.size.x, fh, orr.size.y),
					"concrete", tint.darkened(0.25))
	# 装饰层：地毯/体操垫/门-门动线带（贴地、不阻挡）
	for dc in h.manifest.get("decor", []):
		var dd3: Dictionary = dc
		var dr3: Rect2 = asr.as_rect(dd3.get("rect", []))
		var dfloor := int(dd3.get("floor", 1))
		var dy := float(dfloor - 1) * floor_h
		var dcenter := dr3.get_center()
		var dk := str(dd3.get("kind", "rug"))
		var zt2: int = int(h._zone_for_archetype(
			str(h._room_by_id.get(str(dd3.get("room_id", "")), {}).get("archetype", "")), dfloor))
		var tint2: Color = tint_for(zt2)
		if dk == "band":
			_box(Vector3(dcenter.x, dy + 0.015, dcenter.y),
				Vector3(dr3.size.x, 0.03, dr3.size.y), "rubber", Color("8d9b9a"))
		elif dk == "mat":
			_box(Vector3(dcenter.x, dy + 0.03, dcenter.y),
				Vector3(dr3.size.x, 0.06, dr3.size.y), "cloth", tint2.darkened(0.05))
		else:
			_box(Vector3(dcenter.x, dy + 0.012, dcenter.y),
				Vector3(dr3.size.x, 0.025, dr3.size.y), "cloth", tint2.lightened(0.2))
	# 楼梯：一层 portal 留空 + 踏步塔
	for st in h.manifest.get("stairs", []):
		var sd: Dictionary = st
		var p1 := Rect2()
		var p2 := Rect2()
		for portal in sd.get("portals", []):
			var pd: Dictionary = portal
			if int(pd.get("floor", 0)) == 1:
				p1 = asr.as_rect(pd.get("rect", []))
			else:
				p2 = asr.as_rect(pd.get("rect", []))
		if p1.size.x <= 0.0 or p2.size.x <= 0.0:
			continue
		var pc := p2.get_center()
		var steps := 9
		for k in range(steps):
			var t := float(k) / float(steps)
			_box(Vector3(pc.x, floor_h * (1.0 - t) - 0.2, pc.y - 0.8 + t * 1.6),
				Vector3(1.5, 0.18, 0.24), "steel", Color("727e85"))
		_box(Vector3(p1.get_center().x, 0.02, p1.get_center().y),
			Vector3(1.7, 0.06, 1.7), "rubber", Color("8d9b9a"))

## 有机建筑渲染：房间=细胞团、走廊=显式开凿的细胞。
## 墙只画在"房间细胞 ↔ 非本房细胞"的边界边上，门开在 door 细胞处。
## 这样看到的轮廓就是生成器真正长出来的形状（凸齿、缺口、斜角都在）。
## 房间净高：公共大空间挑高，私室压低——"房间感"的一半来自层高差
func _room_height(arch: String) -> float:
	match arch:
		"common_court", "dining_kitchen", "maker":
			return 3.15
		"unit_hall_1", "unit_hall_2":
			return 2.95
		"lounge", "reading", "movement", "maintenance", "display", "archive", "storage":
			return 2.7
		_:
			return 2.55

func _build_pcg_cells(_data: Dictionary) -> void:
	var h = habitat
	var cell_m := float(h.manifest.get("cell_m", 0.5))
	var VALV = preload("res://building_room_graph.gd")
	var asr = VALV.new()
	var floor_h: float = float(h.FLOOR_H)
	var wall_h := 2.4
	# 二层在生成器里整体平移了 f2_shift 格：渲染只减这个平移
	# （适配器为寻路加的 F2_OFF 不能进渲染，否则二楼被画到 60m 外）
	var f2s_arr: Array = h.manifest.get("f2_shift_cells", [0, 200])
	var f2_vec := Vector2(float(f2s_arr[0]), float(f2s_arr[1])) * cell_m
	var f2y := int(f2s_arr[1])
	# 剖切方向：相机在东南上方，朝相机的墙让开、远端保留
	var to_cam := Vector2(target.x, target.z) - Vector2(camera.position.x, camera.position.z)
	to_cam = to_cam.normalized() if to_cam.length() > 0.001 else Vector2(0, 1)
	# 一层房间暖光上限（只给大房间，避免灯光遍地）
	var room_lamp_budget := 10
	# 楼板：只铺**房间与走廊、中庭**本身的细胞，不再铺一张大方形底板。
	# 外圈只沿围护边补一圈 0.18m 的勒脚（表示建筑落地），其余留空。
	var interior_any: Dictionary = {}
	for ic0 in h.manifest.get("interior_cells", []):
		interior_any[Vector2i(int(ic0[0]), int(ic0[1]))] = true
	if not interior_any.is_empty():
		for ic1 in interior_any.keys():
			var c1: Vector2i = ic1
			var is_f2a := c1.y >= f2y / 2
			if preview_floor > 0 and (2 if is_f2a else 1) != preview_floor:
				continue
			var r1 := Vector2(c1) * cell_m
			if is_f2a:
				r1 = r1 - f2_vec
			var yb1 := float(h.FLOOR_H) if is_f2a else 0.0
			for d1 in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if interior_any.has(c1 + d1):
					continue
				var mid1 := r1 + Vector2.ONE * (cell_m * 0.5) + Vector2(d1) * (cell_m * 0.5)
				var ws1 := Vector3(0.22, 0.34, cell_m) if d1.x != 0 else Vector3(cell_m, 0.34, 0.22)
				_box(Vector3(mid1.x, yb1 - 0.17, mid1.y), ws1, "concrete", Color("9d978a"))
	# 每间房：地板 / 墙 / 门 / 灯 / 标签
	for rv in h.rooms_virtual:
		var cells: Array = rv.cells_v
		var zone_i := int(rv.zone)
		var floor_i := int(rv.floor)
		if preview_floor > 0 and floor_i != preview_floor:
			continue
		var tint: Color = tint_for(zone_i)
		var base_y := float(floor_i - 1) * floor_h
		var rh := _room_height(str(rv.archetype))
		var shift := Vector2.ZERO
		if floor_i == 2:
			# 适配器已把二层的 f2_shift 还原，只剩寻路用的 F2_OFF（x 方向 60m）要减
			shift = -Vector2(h.F2_OFF.x, 0.0)
		var rlo := Vector2(1e9, 1e9)
		var rhi := Vector2(-1e9, -1e9)
		for c in cells:
			var cw := Vector2(c as Vector2i) * cell_m + shift
			rlo = Vector2(minf(rlo.x, cw.x), minf(rlo.y, cw.y))
			rhi = Vector2(maxf(rhi.x, cw.x + cell_m), maxf(rhi.y, cw.y + cell_m))
		var rect2 := Rect2(rlo, rhi - rlo)
		var c2 := rect2.get_center()
		var in_room: Dictionary = {}
		for c in cells:
			in_room[c] = true
		# 地板：每个细胞一块
		for c in cells:
			var cc: Vector2i = c
			var wp := Vector2(cc) * cell_m + shift + Vector2.ONE * (cell_m * 0.5)
			_box(Vector3(wp.x, base_y - 0.18, wp.y),
				Vector3(cell_m, 0.14, cell_m), "floor", tint.lightened(0.46))
		# 门细胞集合（本房）
		var door_cells: Dictionary = {}
		for dd in (h.manifest.get("doors", []) as Array):
			var door: Dictionary = dd
			if str(door.get("room_id", "")) != str(rv.id):
				continue
			var dc: Array = door.get("cells", [])
			if dc.size() >= 1:
				door_cells[Vector2i(int(dc[0][0]), int(dc[0][1]))] = true
		# 墙：房间细胞朝外的 4 条边；门所在边留口（门楣保留）
		for c in cells:
			var cc2: Vector2i = c
			var wp2 := Vector2(cc2) * cell_m + shift
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = cc2 + d
				if in_room.has(q):
					continue
				var is_door := door_cells.has(cc2) and not door_cells.has(q)
				var mid := wp2 + Vector2.ONE * (cell_m * 0.5) + Vector2(d) * (cell_m * 0.5)
				# 近侧剖切：朝相机的那半圈墙只留 1.0m，剖开才看得见室内
				var near := (mid - c2).dot(to_cam) < 0.0
				var seg_h := 1.0 if near else rh
				if is_door:
					# 门楣（远端才画，近端剖开）
					if not near:
						_box(Vector3(mid.x, base_y + 2.05 + (rh - 2.05) * 0.5, mid.y),
							Vector3(cell_m, rh - 2.05, cell_m), "wall", Color("e6dfd0"))
					_box(Vector3(mid.x, base_y + 0.03, mid.y),
						Vector3(cell_m * 0.9, 0.05, cell_m * 0.9), "paint", tint)
					# 门套：两侧竖框（暖木色），让门"有厚度"
					var tvec := Vector2(-d.y, d.x)
					for ssign in [-1.0, 1.0]:
						var post: Vector2 = mid + tvec * (cell_m * 0.5) * float(ssign)
						_box(Vector3(post.x, base_y + 1.05, post.y),
							Vector3(0.09, 2.1, 0.09) if d.x != 0 else Vector3(0.09, 2.1, 0.09),
							"paper", Color("8a6f52"))
					continue
				# 真倒角：这条边的两端若都是凸角，就把边各缩进 CHAMFER 并补 45° 斜段
				var CH := 0.30
				var axis := Vector2(d)
				# 这条边的两个端点（沿垂直于 d 的方向）
				var t_dir := Vector2(-axis.y, axis.x)
				var e0 := Vector2(cc2) * cell_m + shift + Vector2.ONE * (cell_m * 0.5) + Vector2(d) * (cell_m * 0.5) - t_dir * (cell_m * 0.5)
				var e1 := e0 + t_dir * cell_m
				var cut0 := _is_convex_corner(in_room, cc2, d, -1.0)
				var cut1 := _is_convex_corner(in_room, cc2, d, 1.0)
				var a0 := e0 + t_dir * (CH if cut0 else 0.0)
				var a1 := e1 - t_dir * (CH if cut1 else 0.0)
				_draw_wall_between(a0, a1, base_y, seg_h, 0.18, tint, near)
				if cut0:
					_draw_chamfer(e0, d, -1.0, base_y, seg_h, CH, tint, near)
				if cut1:
					_draw_chamfer(e1, d, 1.0, base_y, seg_h, CH, tint, near)
		# 房间横梁：暂不绘制——没有天花时梁会像悬空木板（等屋顶/天花方案定案后再开）
		if false and cells.size() >= 40:
			var along_x: bool = rect2.size.x >= rect2.size.y
			for t in [0.32, 0.68]:
				if along_x:
					_box(Vector3(rect2.position.x + rect2.size.x * 0.5,
						base_y + wall_h - 0.16, rect2.position.y + rect2.size.y * t),
						Vector3(rect2.size.x * 0.92, 0.18, 0.2), "paint", tint.darkened(0.35))
				else:
					_box(Vector3(rect2.position.x + rect2.size.x * t,
						base_y + wall_h - 0.16, rect2.position.y + rect2.size.y * 0.5),
						Vector3(0.2, 0.18, rect2.size.y * 0.92), "paint", tint.darkened(0.35))
		# 天花：分层预览时盖住远离相机的一半（近侧剖开），配合层高差形成"房间"
		if preview_floor > 0:
			for c in cells:
				var ccT: Vector2i = c
				var wpt := Vector2(ccT) * cell_m + shift + Vector2.ONE * (cell_m * 0.5)
				if (wpt - c2).dot(to_cam) < 0.0:
					continue
				_box(Vector3(wpt.x, base_y + rh + 0.07, wpt.y),
					Vector3(cell_m + 0.02, 0.14, cell_m + 0.02), "paper", Color("f2ecdc"))
			# 房心吊顶灯板：发光板把天花底面照亮，房间才不是黑盒子
			var lamp_w := clampf(sqrt(float(cells.size())) * cell_m * 0.34, 0.6, 1.8)
			_box(Vector3(c2.x, base_y + rh - 0.04, c2.y),
				Vector3(lamp_w, 0.06, lamp_w), "white", Color("fff4dd"))
			# 剖切边缘的灯槽：暖光线让室内"被照亮"而不是黑窟窿
			for c in cells:
				var ccV: Vector2i = c
				var wpv := Vector2(ccV) * cell_m + shift + Vector2.ONE * (cell_m * 0.5)
				if (wpv - c2).dot(to_cam) < 0.0:
					continue
				var open_near := false
				for dN in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var qN: Vector2i = ccV + dN
					if not in_room.has(qN):
						continue
					var wpn := Vector2(qN) * cell_m + shift + Vector2.ONE * (cell_m * 0.5)
					if (wpn - c2).dot(to_cam) < 0.0:
						open_near = true
						break
				if open_near:
					_box(Vector3(wpv.x, base_y + rh - 0.06, wpv.y),
						Vector3(cell_m * 0.9, 0.05, cell_m * 0.9), "amber")
		# 房间边缘突起：外露边 ≥3 的格子是"凸出体"，给它一根真实壁柱（柱身+柱头+柱础），
		# 这样锯齿边不是薄墙皮，而是有可感结构的体块。
		for c in cells:
			var ccP: Vector2i = c
			var exposed := 0
			for dP in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if not in_room.has(ccP + dP):
					exposed += 1
			if exposed < 2:
				continue
			var wpP := Vector2(ccP) * cell_m + shift + Vector2.ONE * (cell_m * 0.5)
			var size_p := 0.34 if exposed >= 3 else 0.26
			var pil_h := rh
			_box(Vector3(wpP.x, base_y + pil_h * 0.5, wpP.y),
				Vector3(size_p, pil_h, size_p), "paper", Color("e9e0cd"))
			# 柱础 / 柱头（略外扩，形成"有构造的柱"）
			_box(Vector3(wpP.x, base_y + 0.07, wpP.y),
				Vector3(size_p + 0.12, 0.14, size_p + 0.12), "concrete", Color("cdc4b0"))
			_box(Vector3(wpP.x, base_y + pil_h - 0.09, wpP.y),
				Vector3(size_p + 0.14, 0.18, size_p + 0.14), "concrete", Color("d8cfbb"))
		_build_ceiling_fixture(str(rv.archetype), rect2, base_y + rh, tint)
		# 房间暖光：给少数房间加真实点光，室内才有"灯下有人"的层次（限量，避免灯海）
		if floor_i == 1 and room_lamp_budget > 0 and cells.size() >= 20:
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(c2.x, base_y + rh - 0.55, c2.y)
			lamp.light_color = Color("ffd9a8")
			lamp.light_energy = 1.15
			lamp.omni_range = maxf(3.4, sqrt(rect2.size.x * rect2.size.y) * 0.9)
			lamp.omni_attenuation = 1.4
			lamp.shadow_enabled = false
			if model_root != null:
				model_root.add_child(lamp)
			room_lamp_budget -= 1
		_label(str(rv.label), Vector3(c2.x, base_y + rh + 0.35, c2.y),
			tint.lightened(0.35), 20)
	# 走廊：铺一条略不同色的地坪，让"路"读得出来
	# 小厅（交汇/楼梯口/大房入口）用地坪另一色 + 顶灯，读出"节点膨出"的节奏
	var hall_cells: Dictionary = {}
	for hb in h.manifest.get("halls", []):
		var hc: Array = (hb as Dictionary).get("center", [])
		if hc.size() < 2:
			continue
		var centre := Vector2i(int(hc[0]), int(hc[1]))
		var rad := int(round(float((hb as Dictionary).get("radius_m", 1.0)) / cell_m))
		for dy in range(-rad, rad + 1):
			for dx in range(-rad, rad + 1):
				if dx * dx + dy * dy > rad * rad:
					continue
				hall_cells[centre + Vector2i(dx, dy)] = true
	var f2_off_cells := int(round(h.F2_OFF.x / cell_m))
	for c in h._corridor_cells.keys():
		var cc3: Vector2i = c
		# 判断这格是走廊（不属于任何房间）
		if h._cell_zone.has(cc3):
			continue
		# 二层走廊在虚拟平面里带 F2_OFF 偏移，渲染要还原并抬到二层
		var is_f2c3 := cc3.x >= f2_off_cells
		if preview_floor > 0 and (2 if is_f2c3 else 1) != preview_floor:
			continue
		var wp3 := Vector2(cc3) * cell_m + Vector2.ONE * (cell_m * 0.5)
		var yb3 := 0.0
		if is_f2c3:
			wp3.x -= h.F2_OFF.x
			yb3 = float(h.FLOOR_H)
		if hall_cells.has(cc3):
			_box(Vector3(wp3.x, yb3 - 0.19, wp3.y), Vector3(cell_m, 0.12, cell_m), "concrete", Color("c2bcae"))
		else:
			_box(Vector3(wp3.x, yb3 - 0.2, wp3.y), Vector3(cell_m, 0.12, cell_m), "concrete", Color("b4afa3"))
	# 小厅顶灯：只给交汇/楼梯口，且限量（铺满会变成一条发光白带）
	var lamp_budget := 18
	for h2 in h.manifest.get("halls", []):
		if lamp_budget <= 0:
			break
		var hk := str((h2 as Dictionary).get("kind", ""))
		if hk != "junction" and hk != "stair":
			continue
		var hc2: Array = (h2 as Dictionary).get("center", [])
		if hc2.size() < 2:
			continue
		var cp := (Vector2(int(hc2[0]), int(hc2[1])) + Vector2.ONE * 0.5) * cell_m
		if h.floor_of(cp) == 2:
			continue
		_box(Vector3(cp.x, 2.24, cp.y), Vector3(0.42, 0.08, 0.42), "amber")
		lamp_budget -= 1
	# 围护：外墙 + 女儿墙 + 窗。室内细胞 ↔ 室外的那条边就是外墙；
	# 朝相机的段落剖开（否则整面立面把室内挡死），远端保留全高并在顶上翻 0.5m 女儿墙。
	var interior_set: Dictionary = {}
	for ic in h.manifest.get("interior_cells", []):
		var icc := Vector2i(int(ic[0]), int(ic[1]))
		if preview_floor > 0:
			var icf := 2 if icc.y >= f2y / 2 else 1
			if icf != preview_floor:
				continue
		interior_set[icc] = true
	var atrium_set: Dictionary = {}
	for ac in h.manifest.get("atrium_cells", []):
		atrium_set[Vector2i(int(ac[0]), int(ac[1]))] = true
	if not interior_set.is_empty():
		for ic2 in interior_set.keys():
			var cell2: Vector2i = ic2
			var is_f2 := cell2.y >= f2y / 2
			var real := Vector2(cell2) * cell_m
			if is_f2:
				real = real - f2_vec - Vector2(h.F2_OFF.x, 0.0)
			var ybase := float(h.FLOOR_H) if is_f2 else 0.0
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = cell2 + d
				if interior_set.has(n):
					continue
				var mid := real + Vector2.ONE * (cell_m * 0.5) + Vector2(d) * (cell_m * 0.5)
				var toward := (mid - Vector2(target.x, target.z)).dot(to_cam) < 0.0
				var wsize2 := Vector3(0.26, wall_h + 0.5, cell_m + 0.02) if d.x != 0 \
					else Vector3(cell_m + 0.02, wall_h + 0.5, 0.26)
				if toward:
					# 剖切侧：只留 0.9m 基座，露出室内
					_box(Vector3(mid.x, ybase + 0.45, mid.y),
						Vector3(wsize2.x, 0.9, wsize2.z), "concrete", Color("b9c1b6"))
					continue
				# 每 7 格一扇窗：下墙 + 窗 + 上墙
				var win := ((cell2.x * 3 + cell2.y * 5) % 7) == 0
				if win:
					_box(Vector3(mid.x, ybase + 0.42, mid.y),
						Vector3(wsize2.x, 0.84, wsize2.z), "wall", Color("c9d0c4"))
					_box(Vector3(mid.x, ybase + 2.05, mid.y),
						Vector3(wsize2.x, 0.9, wsize2.z), "wall", Color("c9d0c4"))
					_box(Vector3(mid.x, ybase + 1.45, mid.y),
						Vector3(wsize2.x * 0.6, 0.32, wsize2.z * 1.06),
						"signal", Color("9fc3b4"))
				else:
					_box(Vector3(mid.x, ybase + (wall_h + 0.5) * 0.5, mid.y), wsize2,
						"concrete", Color("b9c1b6"))
	# 屋顶：只在**全景**（preview_floor == 0）时盖，分层预览时隐藏，
	# 这样"有屋顶"与"看室内"互不冲突。
	if preview_floor == 0:
		for ic3 in h.manifest.get("interior_cells", []):
			var c4 := Vector2i(int(ic3[0]), int(ic3[1]))
			var is_f2c := c4.y >= f2y / 2
			var real3 := Vector2(c4) * cell_m
			if is_f2c:
				real3 = real3 - f2_vec - Vector2(h.F2_OFF.x, 0.0)
			var ytop := (float(h.FLOOR_H) if is_f2c else 0.0) + wall_h + 0.55
			var wc := real3 + Vector2.ONE * (cell_m * 0.5)
			_box(Vector3(wc.x, ytop, wc.y), Vector3(cell_m + 0.02, 0.14, cell_m + 0.02),
				"concrete", Color("6f7b76"))
	# 中庭：室内广场铺深色石材
	for ac2 in atrium_set.keys():
		var cell3: Vector2i = ac2
		var is_f2b := cell3.y >= f2y / 2
		var real2 := Vector2(cell3) * cell_m
		if is_f2b:
			real2 = real2 - f2_vec - Vector2(h.F2_OFF.x, 0.0)
		var yb2 := float(h.FLOOR_H) if is_f2b else 0.0
		var wpc := real2 + Vector2.ONE * (cell_m * 0.5)
		_box(Vector3(wpc.x, yb2 - 0.185, wpc.y), Vector3(cell_m, 0.12, cell_m),
			"concrete", Color("7f8b84"))
	# 家具：按 kind 分化几何（同 v4 的映射，坐标来自障碍 rect）
	for ob in h.manifest.get("obstacles", []):
		var od: Dictionary = ob
		var orr: Rect2 = asr.as_rect(od.get("rect", []))
		var ofloor := int(od.get("floor", 1))
		var f2s: Array = h.manifest.get("f2_shift_cells", [0, 200])
		if ofloor == 2:
			orr = Rect2(orr.position - Vector2(float(f2s[0]), float(f2s[1])) * cell_m - Vector2(h.F2_OFF.x, 0.0), orr.size)
		var oy := float(ofloor - 1) * floor_h
		var oc := orr.get_center()
		var fkind := str(od.get("kind", "crate"))
		var fh: float = float(od.get("h_m", 0.8))
		var zt: int = int(h._cell_zone.get(h._cell_of(oc), 0))
		var ftint: Color = tint_for(zt)
		match fkind:
			"bed":
				_box(Vector3(oc.x, oy + fh * 0.5, oc.y), Vector3(orr.size.x, fh, orr.size.y),
					"cloth", ftint.darkened(0.1))
				# 被面：浅色床罩，床头再压一条深色翻边，读得出"床"
				_box(Vector3(oc.x, oy + fh + 0.03, oc.y),
					Vector3(orr.size.x * 0.94, 0.06, orr.size.y * 0.88), "cloth",
					ftint.lightened(0.35))
				_box(Vector3(oc.x - orr.size.x * 0.38, oy + fh + 0.09, oc.y),
					Vector3(orr.size.x * 0.18, 0.1, orr.size.y * 0.7), "white",
					Color("e8e2d2"))
			"pillow":
				_box(Vector3(oc.x, oy + fh * 0.5, oc.y), Vector3(orr.size.x, fh, orr.size.y),
					"white", Color("cfd8cf"))
			"table", "desk", "coffee":
				_box(Vector3(oc.x, oy + fh - 0.04, oc.y),
					Vector3(orr.size.x + 0.12, 0.08, orr.size.y + 0.12), "paper", ftint.lightened(0.05))
				_box(Vector3(oc.x, oy + (fh - 0.1) * 0.5, oc.y),
					Vector3(orr.size.x * 0.7, fh - 0.1, orr.size.y * 0.7), "dark")
			"bench", "stool", "chair", "sofa":
				_box(Vector3(oc.x, oy + fh * 0.5, oc.y), Vector3(orr.size.x, fh, orr.size.y),
					"cloth", ftint.darkened(0.22))
			"shelf", "rack", "locker":
				_box(Vector3(oc.x, oy + fh * 0.5, oc.y), Vector3(orr.size.x, fh, orr.size.y),
					"paper", Color("a08a68"))
				for lv in range(1, maxi(2, int(fh / 0.45))):
					_box(Vector3(oc.x, oy + 0.42 * float(lv), oc.y),
						Vector3(orr.size.x + 0.04, 0.05, orr.size.y + 0.04), "dark")
			"counter", "sink", "machine":
				_box(Vector3(oc.x, oy + fh * 0.5, oc.y), Vector3(orr.size.x, fh, orr.size.y),
					"steel", Color("b7c3c6"))
				if fkind == "sink":
					_box(Vector3(oc.x, oy + fh + 0.12, oc.y), Vector3(0.08, 0.26, 0.08),
						"steel", Color("8fa0a6"))
			"partition":
				_box(Vector3(oc.x, oy + fh * 0.5, oc.y), Vector3(orr.size.x, fh, orr.size.y),
					"wall", Color("cfd6c9"))
			"column":
				_box(Vector3(oc.x, oy + floor_h * 0.5, oc.y),
					Vector3(orr.size.x, floor_h, orr.size.y), "concrete", Color("8a989c"))
			"plant":
				_box(Vector3(oc.x, oy + 0.16, oc.y),
					Vector3(orr.size.x * 0.7, 0.32, orr.size.y * 0.7), "rust", Color("8a6f52"))
				_box(Vector3(oc.x, oy + fh * 0.62, oc.y),
					Vector3(orr.size.x * 0.9, fh * 0.7, orr.size.y * 0.9), "cloth", Color("6f9366"))
			"board", "panel":
				_box(Vector3(oc.x, oy + fh * 0.5, oc.y), Vector3(orr.size.x, fh, orr.size.y),
					"dark", Color("4d565e"))
				_box(Vector3(oc.x, oy + fh * 0.55, oc.y),
					Vector3(orr.size.x * 0.8, fh * 0.5, maxf(0.05, orr.size.y + 0.06)),
					"signal", Color("7fae9c"))
			"pedestal":
				_box(Vector3(oc.x, oy + fh * 0.5, oc.y), Vector3(orr.size.x, fh, orr.size.y),
					"wall", Color("d3d8cc"))
				_box(Vector3(oc.x, oy + fh + 0.08, oc.y), Vector3(0.22, 0.16, 0.22),
					"amber", Color("d9ac6f"))
			"crate", "bin":
				_box(Vector3(oc.x, oy + fh * 0.5, oc.y), Vector3(orr.size.x, fh, orr.size.y),
					"rust", Color("93765c"))
			"cot":
				_box(Vector3(oc.x, oy + fh * 0.5, oc.y), Vector3(orr.size.x, fh, orr.size.y),
					"steel", Color("aab6ba"))
			_:
				_box(Vector3(oc.x, oy + fh * 0.5, oc.y), Vector3(orr.size.x, fh, orr.size.y),
					"concrete", ftint.darkened(0.25))
	# 装饰：地毯/垫/动线带
	for dc in h.manifest.get("decor", []):
		var dd3: Dictionary = dc
		var dr3: Rect2 = asr.as_rect(dd3.get("rect", []))
		var dfloor := int(dd3.get("floor", 1))
		var f2s2: Array = h.manifest.get("f2_shift_cells", [0, 200])
		if dfloor == 2:
			dr3 = Rect2(dr3.position - Vector2(float(f2s2[0]), float(f2s2[1])) * cell_m
				- Vector2(h.F2_OFF.x, 0.0), dr3.size)
		var dy := float(dfloor - 1) * floor_h
		var dcenter := dr3.get_center()
		var dk := str(dd3.get("kind", "rug"))
		var zt2: int = int(h._cell_zone.get(h._cell_of(dcenter), 0))
		var tint2: Color = tint_for(zt2)
		if dk == "band":
			_box(Vector3(dcenter.x, dy + 0.015, dcenter.y),
				Vector3(dr3.size.x, 0.03, dr3.size.y), "rubber", Color("8d9b9a"))
		elif dk == "mat":
			_box(Vector3(dcenter.x, dy + 0.03, dcenter.y),
				Vector3(dr3.size.x, 0.06, dr3.size.y), "cloth", tint2.darkened(0.05))
		else:
			_box(Vector3(dcenter.x, dy + 0.012, dcenter.y),
				Vector3(dr3.size.x, 0.025, dr3.size.y), "cloth", tint2.lightened(0.2))
	# 楼梯：踏步塔 + 一层落地口
	for st in h.manifest.get("stairs", []):
		var sd: Dictionary = st
		var pf1 := Vector2.ZERO
		var pf2 := Vector2.ZERO
		for portal in sd.get("portals", []):
			var pd: Dictionary = portal
			var pcells: Array = pd.get("cells", [])
			if pcells.is_empty():
				continue
			var pc := Vector2i(int(pcells[0][0]), int(pcells[0][1]))
			var wp4 := Vector2(pc) * cell_m + Vector2.ONE * (cell_m * 0.5)
			if int(pd.get("floor", 0)) == 1:
				pf1 = wp4
			else:
				var f2s3: Array = h.manifest.get("f2_shift_cells", [0, 200])
				pf2 = wp4 - Vector2(float(f2s3[0]), float(f2s3[1])) * cell_m - Vector2(h.F2_OFF.x, 0.0)
		if pf1 == Vector2.ZERO or pf2 == Vector2.ZERO:
			continue
		# 楼梯必须落在**一层**那间房的地面上（计划位置用 pf1），沿 +z 爬升到二层板面，
		# 而不是画在二层落点的投影上（那样会飘到楼外）。
		var steps := 12
		var rise := floor_h
		for k in range(steps):
			var t := float(k) / float(steps)
			_box(Vector3(pf1.x, rise * t + 0.08, pf1.y + 0.5 + t * 3.0),
				Vector3(1.5, 0.16, 0.28), "steel", Color("8d8577"))
		# 二层平台（与二层楼面同高，落在 pf2 上，作为上下层的接口）
		_box(Vector3(pf1.x, rise + 0.02, pf1.y + 3.7), Vector3(1.7, 0.12, 1.1),
			"concrete", Color("c8c0ae"))
		_box(Vector3(pf2.x, rise + 0.02, pf2.y), Vector3(1.7, 0.12, 1.7),
			"concrete", Color("c8c0ae"))
		# 一层落地口（楼梯口的地面标识，玩家点这里"上楼"）
		_box(Vector3(pf1.x, 0.02, pf1.y), Vector3(1.7, 0.06, 1.7), "amber", Color("e8bb7c"))
		# 栏杆
		for k in range(steps):
			var t2 := float(k) / float(steps)
			_box(Vector3(pf1.x - 0.78, rise * t2 + 0.55, pf1.y + 0.5 + t2 * 3.0),
				Vector3(0.06, 1.0, 0.06), "steel", Color("9aa3a6"))

## 凸角判定：本格是房间、朝外的邻格是室外、且沿边方向的邻格也是室外 → 外凸 90° 角
func _is_convex_corner(in_room: Dictionary, c: Vector2i, d: Vector2i, end: float) -> bool:
	var t_dir := Vector2i(-d.y, d.x)
	var side := t_dir * int(end)
	return not in_room.has(c + side)

## 画一段墙（任意方向，含 45°）：墙体 + 护墙板 + 踢脚
func _draw_wall_between(a: Vector2, b: Vector2, base_y: float, h: float,
		thick: float, tint: Color, near: bool) -> void:
	var diff := b - a
	var length := diff.length()
	if length < 0.02:
		return
	var mid := (a + b) * 0.5
	var yaw := -atan2(diff.y, diff.x)
	_box_rot(Vector3(mid.x, base_y + h * 0.5, mid.y), Vector3(length, h, thick), yaw,
		"paper", Color("f0e9da"))
	# 护墙板与踢脚沿同一条线（略缩，贴在内侧）
	if length > 0.12:
		_box_rot(Vector3(mid.x, base_y + minf(0.45, h * 0.45), mid.y),
			Vector3(length, minf(0.8, h * 0.8), thick + 0.02), yaw, "paint", tint.darkened(0.55))
		_box_rot(Vector3(mid.x, base_y + 0.04, mid.y),
			Vector3(length, 0.08, thick + 0.04), yaw, "rubber", Color("5f6a66"))

## 45° 倒角段：把凸角两侧墙各缩进 CH，再用一段斜墙接上（真正的斜边，不是叠块）
func _draw_chamfer(corner: Vector2, d: Vector2i, end: float, base_y: float,
		h: float, CH: float, tint: Color, near: bool) -> void:
	var t_dir := Vector2(-d.y, d.x)
	var p1 := corner - t_dir * end * CH
	var p2 := corner + Vector2(d) * CH
	_draw_wall_between(p1, p2, base_y, h, 0.18, tint, near)

func _wall_seg(side: String, lo: float, hi: float, along: float, base_y: float,
		hgt: float, col: Color) -> void:
	if hi - lo <= 0.02 or hgt <= 0.02:
		return
	var mid := (lo + hi) * 0.5
	match side:
		"n", "s":
			_box(Vector3(mid, base_y + hgt * 0.5, along), Vector3(hi - lo, hgt, 0.22), "wall", col)
		"w", "e":
			_box(Vector3(along, base_y + hgt * 0.5, mid), Vector3(0.22, hgt, hi - lo), "wall", col)

## 踢脚/护墙板：房间内侧 0.85m 高的彩色带，让每间房有自己的墙面性格
func _wainscot(side: String, lo: float, hi: float, along: float, base_y: float,
		rect: Rect2, tint: Color) -> void:
	if hi - lo <= 0.1:
		return
	var mid := (lo + hi) * 0.5
	var off := 0.135
	var col := tint.darkened(0.55)
	match side:
		"n":
			_box(Vector3(mid, base_y + 0.45, along + off), Vector3(hi - lo, 0.9, 0.03), "paint", col)
		"s":
			_box(Vector3(mid, base_y + 0.45, along - off), Vector3(hi - lo, 0.9, 0.03), "paint", col)
		"w":
			_box(Vector3(along + off, base_y + 0.45, mid), Vector3(0.03, 0.9, hi - lo), "paint", col)
		"e":
			_box(Vector3(along - off, base_y + 0.45, mid), Vector3(0.03, 0.9, hi - lo), "paint", col)

## 顶部灯具按房型变化：中庭 2×2 方灯、餐厨长条、卧室单方灯、档案/展示双条…
func _build_ceiling_fixture(arch: String, rect: Rect2, ceil_y: float, tint: Color) -> void:
	var c := rect.get_center()
	var y := ceil_y - 0.12
	match arch:
		"common_court":
			for sx in [-1, 1]:
				for sz in [-1, 1]:
					_box(Vector3(c.x + sx * rect.size.x * 0.22, y, c.y + sz * rect.size.y * 0.22),
						Vector3(0.9, 0.1, 0.9), "white")
		"dining_kitchen", "maker", "maintenance":
			_box(Vector3(c.x, y, c.y), Vector3(minf(3.2, rect.size.x * 0.5), 0.1, 0.24), "white")
			_box(Vector3(c.x, y + 0.02, c.y), Vector3(0.3, 0.06, 0.3), "amber")
		"reading", "archive", "display":
			for sz in [-1, 1]:
				_box(Vector3(c.x, y, c.y + sz * rect.size.y * 0.24),
					Vector3(minf(2.4, rect.size.x * 0.45), 0.1, 0.18), "white")
		"bedroom", "interview_a", "interview_b":
			_box(Vector3(c.x, y, c.y - 0.3), Vector3(0.42, 0.12, 0.42), "white")
			_box(Vector3(c.x, y + 0.04, c.y - 0.3), Vector3(0.16, 0.04, 0.16), "amber")
		"lounge", "movement":
			_box(Vector3(c.x, y, c.y), Vector3(1.4, 0.1, 0.2), "amber")
		"unit_hall_1", "unit_hall_2":
			_box(Vector3(c.x, y, c.y), Vector3(0.5, 0.1, 0.5), "white")
		"storage":
			_box(Vector3(c.x, y, c.y), Vector3(0.28, 0.1, 0.28), "amber")
		_:
			if rect.size.x > 4.0:
				_box(Vector3(c.x, y, rect.position.y + 0.16),
					Vector3(minf(2.0, rect.size.x * 0.4), 0.12, 0.14), "white")

func _build_material_lab() -> void:
	var keys = ["concrete","wall","floor","steel","paint","cloth","paper","rubber"]
	var names = ["混凝土","灰泥 / 墙漆","地坪","拉丝钢","涂漆钢","织物","纸档案","橡胶"]
	_box(Vector3(0,-0.7,0),Vector3(17,0.4,9),"concrete",Color("727e84"))
	for i in range(keys.size()):
		var c=Vector3(-6.0+(i%4)*4.0,0,-2.2+(i/4)*4.2)
		_box(c+Vector3(0,-0.2,0),Vector3(2.8,0.25,2.8),"dark")
		_box(c+Vector3(-0.35,0.65,0),Vector3(1.6,1.5,1.7),keys[i])
		for n in range(3):
			_box(c+Vector3(0.8,0.1+n*0.35,0.75-n*0.35),Vector3(0.6,0.32,0.6),keys[i])
		_label(names[i],c+Vector3(0,2.1,0),Color("deded1"),31)
	_label("同一倒角模块 / Albedo + Normal + ORM / 统一灯光",Vector3(0,3,-3.5),Color("b1c7c5"),32)

func set_labels(enabled: bool) -> void:
	show_labels = enabled
	for node in labels:
		if is_instance_valid(node): node.visible = enabled

func set_quality(enabled: bool) -> void:
	quality = enabled
	viewport.msaa_3d = Viewport.MSAA_4X if enabled else Viewport.MSAA_2X
	environment.ssao_enabled = enabled and RenderingServer.get_current_rendering_method() == "forward_plus"
	environment.glow_enabled = enabled
	environment.fog_enabled = enabled

func set_view_mode(mode: String) -> void:
	presentation = mode
	target = Vector3(0,0,0.5)
	distance = 20.0 if mode=="materials" else 23.0
	selected_zone = -1
	refresh(snapshot)
	_update_camera()

func focus_zone(index: int) -> void:
	if index<0 or index>=zone_positions.size():
		target=Vector3(0,0,0.5)
		distance=23.0
	else:
		target=zone_positions[index]+Vector3(0,0.5,0)
		distance=7.8
	selected_zone=index
	_update_camera()

func _update_camera() -> void:
	if camera == null: return
	camera.size = distance
	camera.position = target+Vector3(sin(angle)*18.0,18.0*elevation,cos(angle)*18.0)
	camera.look_at(target)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT: dragging=event.pressed
		if event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_UP:
			distance=maxf(4.0,distance-0.8);_update_camera()
		if event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
			distance=minf(32.0,distance+0.8);_update_camera()
	if event is InputEventMouseMotion and dragging:
		angle-=event.relative.x*0.008
		elevation=clampf(elevation+event.relative.y*0.004,0.4,1.5)
		_update_camera()
