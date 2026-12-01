extends Node3D
## 真实三维精神图谱：Camera3D + MultiMesh 立方体。
##
## 与前几版的分别：
##   2D shader 版：格面色块 + 假投影。不是真三维。
##   本文件：每个节点是一个**真立方体**（MultiMesh），链路是一串**真立方体**
##           铺成的折线（体素线）。相机是真 Camera3D，可以转。
##           所以"三维体素 / 空间堆叠"是真的，不是投影出来的错觉。
##
## 用法：
##   var view = PsycheGraph3D.new()
##   add_child(view)
##   view.build(spec)           # spec 来自 psyche_graph_3d.build()
##   view.set_autorotate(true)

const BODY = preload("res://voxel_body.gd")
const GEO = preload("res://voxel_geometry.gd")

## 生成一个带白色顶点色属性的立方体网格。
## MultiMesh.use_colors 只有在网格自身有 COLOR 顶点层时才会把实例色传进
## spatial shader 的 COLOR；共享的 voxel_geometry 网格没有这一层，所以颜色全丢。
func _make_cube_mesh(bevel: float) -> ArrayMesh:
	var base: ArrayMesh = GEO.create(bevel)
	var st := SurfaceTool.new()
	st.create_from(base, 0)
	var arrays: Array = st.commit_to_arrays()
	if arrays.size() > 0:
		var vcount: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var colors := PackedColorArray()
		colors.resize(vcount)
		for i in range(vcount):
			colors[i] = Color(1, 1, 1, 1)
		arrays[Mesh.ARRAY_COLOR] = colors
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out

const LINK_CUBE := 0.052          # 链路体素边长
const LINK_STEP := 0.058          # 链路体素间距
const CUBE_BEVEL := 0.008

## 与 reference_palette.json 对齐的四维色
var dim_colors: Array = [
	Color("886843"), Color("437688"), Color("8f466b"), Color("44813f")]
var core_color := Color("c7c3b0")

var spec: Dictionary = {}
var cube_root: Node3D
var camera: Camera3D
var key_light: DirectionalLight3D
var fill_light: DirectionalLight3D
var env: WorldEnvironment

var autorotate := true
var rotate_speed := 0.18
var grown_amount := 0.0          # 0..1 生长进度
var _target_growth := 1.0
var _spinning := 0.0

## 每个节点一个 MultiMeshInstance3D，便于单独做生长缩放
var node_nodes: Dictionary = {}
var link_nodes: Array = []


func _ready() -> void:
	set_process(true)
	_build_camera()
	_build_lights()
	_build_environment()


# ───────────────────────────── 场景基座 ─────────────────────────────

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 38.0
	camera.position = Vector3(1.85, 1.42, 2.55)
	camera.near = 0.05
	camera.far = 40.0
	add_child(camera)
	camera.current = true
	# 必须等节点进树后才能 look_at；否则 Godot 4 报 "Node not inside tree"。
	camera.look_at_from_position(camera.position, Vector3(0.0, 0.12, 0.0), Vector3.UP)


func _build_lights() -> void:
	key_light = DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-46.0, 38.0, 0.0)
	key_light.light_energy = 1.75
	key_light.light_color = Color("fff4e2")
	key_light.shadow_enabled = true
	add_child(key_light)

	fill_light = DirectionalLight3D.new()
	fill_light.rotation_degrees = Vector3(18.0, -132.0, 0.0)
	fill_light.light_energy = 0.62
	fill_light.light_color = Color("8fb4b0")
	add_child(fill_light)


func _build_environment() -> void:
	env = WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.016, 0.024, 0.029)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.32, 0.38, 0.38)
	e.ambient_light_energy = 0.90
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.12
	env.environment = e
	add_child(env)


# ───────────────────────────── 数据 → 几何 ─────────────────────────────

func build(new_spec: Dictionary) -> void:
	spec = new_spec
	clear()
	cube_root = Node3D.new()
	cube_root.name = "Graph"
	add_child(cube_root)

	var nodes: Array = spec.get("nodes", [])
	var by_id: Dictionary = {}
	for n in nodes:
		by_id[str((n as Dictionary).get("id", ""))] = n

	# 节点：每个一个 MultiMesh（一个立方体）
	for n2 in nodes:
		var nd: Dictionary = n2
		var col: Color = core_color if str(nd.get("kind", "")) == "core" else _dim_color(int(nd.get("dim", 0)))
		var size: float = float(nd.get("size", 0.05))
		# 传真实世界坐标，否则所有立方体都堆在原点
		var mmi := _make_cube_instance((nd.get("pos", Vector3.ZERO) as Vector3), size, col)
		mmi.name = "N_" + str(nd.get("id", ""))
		cube_root.add_child(mmi)
		node_nodes[str(nd.get("id", ""))] = mmi

	# 链路：沿两端插值铺体素立方体
	for l in spec.get("links", []):
		var ld: Dictionary = l
		var a: Dictionary = by_id.get(str(ld.get("a", "")), {})
		var b: Dictionary = by_id.get(str(ld.get("b", "")), {})
		if a.is_empty() or b.is_empty():
			continue
		var pa: Vector3 = a.get("pos", Vector3.ZERO)
		var pb: Vector3 = b.get("pos", Vector3.ZERO)
		# 两段折线：先竖向到中间高度，水平，再竖向 —— 形成"垂落/下沉"的支架感
		var mid := Vector3(pa.x, (pa.y + pb.y) * 0.5, pa.z)
		var corners: Array = [pa, mid, Vector3(pb.x, mid.y, pb.z), pb]
		var col2: Color = _dim_color(int(ld.get("type", 0))).darkened(0.18)
		var width: float = float(ld.get("w", 0.4))
		var mmi2 := _make_link(corners, LINK_CUBE * (0.85 + 0.4 * width), col2)
		cube_root.add_child(mmi2)
		link_nodes.append(mmi2)

	_apply_growth()
	_frame_camera(nodes)


## 一条折线上均匀撒体素立方体
func _make_link(corners: Array, cube_size: float, col: Color) -> MultiMeshInstance3D:
	var points: Array = []
	for i in range(corners.size() - 1):
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[i + 1]
		var seg := a.distance_to(b)
		var steps := maxi(1, int(seg / LINK_STEP))
		for s in range(steps):
			points.append(a.lerp(b, float(s) / float(steps)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _make_cube_mesh(CUBE_BEVEL)
	mm.instance_count = maxi(1, points.size())
	var basis := Basis.IDENTITY.scaled(Vector3(cube_size, cube_size, cube_size))
	for i in range(points.size()):
		mm.set_instance_transform(i, Transform3D(basis, points[i]))
		mm.set_instance_color(i, col)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _cube_material()
	mmi.set_meta("points", points)
	mmi.set_meta("cube_size", cube_size)
	mmi.custom_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
	mmi.extra_cull_margin = 2.0
	return mmi


func _make_cube_instance(pos: Vector3, size: float, col: Color) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _make_cube_mesh(CUBE_BEVEL)
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D(Basis.IDENTITY.scaled(Vector3(size, size, size)), pos))
	mm.set_instance_color(0, col)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _cube_material()
	mmi.set_meta("base_pos", pos)
	mmi.set_meta("size", size)
	# MultiMesh 的 AABB 默认取网格自身（原点附近），实例一分散就被视锥剔除掉。
	# 给一个大包围盒兜住所有实例，否则画面上什么都看不到。
	mmi.custom_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
	mmi.extra_cull_margin = 2.0
	return mmi


const CUBE_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_disabled;

// MultiMesh 的实例色在空间 shader 里以 COLOR 传入。
// StandardMaterial3D 的 vertex_color_use_as_albedo 在 Compatibility 下不读它，
// 所以必须自己写：albedo = COLOR（实例色），再加一点自发光托暗面。
uniform float emission_boost : hint_range(0.0, 1.0) = 0.16;

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.85;
	METALLIC = 0.0;
	SPECULAR = 0.0;
	EMISSION = COLOR.rgb * emission_boost;
}
"""


func _cube_material() -> Material:
	return _shader_material()


var _cached_mat: ShaderMaterial = null

func _shader_material() -> ShaderMaterial:
	if _cached_mat != null:
		return _cached_mat
	var sh := Shader.new()
	sh.code = CUBE_SHADER
	_cached_mat = ShaderMaterial.new()
	_cached_mat.shader = sh
	return _cached_mat


func _old_standard_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	# Compatibility 渲染器下：albedo_color 会与顶点色相乘（实测生效）。
	# 若 albedo 不是纯白，四维色会被压成同一个灰——这正是之前"只有 34 色"的原因。
	m.albedo_color = Color(1, 1, 1, 1)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.72
	m.metallic = 0.0
	# 关掉镜面高光，避免小立方体出现单点过曝
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	# 立方体很小，用轻微自发光把暗面托起来，否则环境光下几面全黑
	m.emission_enabled = true
	m.emission = Color(0.06, 0.07, 0.07)
	return m


func _dim_color(dim: int) -> Color:
	if dim < 0 or dim >= dim_colors.size():
		return dim_colors[0]
	return dim_colors[dim]


func _frame_camera(nodes: Array) -> void:
	if nodes.is_empty():
		return
	var lo := Vector3(9, 9, 9)
	var hi := Vector3(-9, -9, -9)
	for n in nodes:
		var p: Vector3 = (n as Dictionary).get("pos", Vector3.ZERO)
		lo = Vector3(minf(lo.x, p.x), minf(lo.y, p.y), minf(lo.z, p.z))
		hi = Vector3(maxf(hi.x, p.x), maxf(hi.y, p.y), maxf(hi.z, p.z))
	var center := (lo + hi) * 0.5
	var extent := maxf(0.6, (hi - lo).length() * 0.5)
	var dist := extent * 1.45
	camera.position = center + Vector3(dist * 0.55, dist * 0.55, dist * 0.80)
	if camera.is_inside_tree():
		camera.look_at(center, Vector3.UP)
	else:
		camera.look_at_from_position(camera.position, center, Vector3.UP)


# ───────────────────────────── 生长 / 动画 ─────────────────────────────

func set_growth_target(v: float) -> void:
	_target_growth = clampf(v, 0.0, 1.0)
	grown_amount = 0.0
	_apply_growth()


func _apply_growth() -> void:
	var g := clampf(grown_amount, 0.0, 1.0)
	# 节点从小到大
	for id in node_nodes:
		var mmi: MultiMeshInstance3D = node_nodes[id]
		if mmi.multimesh == null or mmi.multimesh.instance_count == 0:
			continue
		var base: Vector3 = mmi.get_meta("base_pos", Vector3.ZERO)
		var size: float = float(mmi.get_meta("size", 0.05))
		var s := size * (0.15 + 0.85 * g)
		mmi.multimesh.set_instance_transform(0, Transform3D(Basis.IDENTITY.scaled(Vector3(s, s, s)), base))
	# 链路按比例显示
	for mmi2 in link_nodes:
		var pts: Array = mmi2.get_meta("points", [])
		var cs: float = float(mmi2.get_meta("cube_size", LINK_CUBE))
		var n := int(round(float(pts.size()) * g))
		mmi2.visible = n > 0
		if n <= 0:
			continue
		mmi2.multimesh.instance_count = mini(n, pts.size())
		var basis := Basis.IDENTITY.scaled(Vector3(cs, cs, cs))
		for i in range(mini(n, pts.size())):
			mmi2.multimesh.set_instance_transform(i, Transform3D(basis, pts[i]))


func _process(delta: float) -> void:
	if grown_amount < _target_growth:
		grown_amount = minf(_target_growth, grown_amount + delta * 0.85)
		_apply_growth()
	if autorotate and cube_root != null:
		_spinning += delta * rotate_speed
		cube_root.rotation.y = _spinning


func set_autorotate(v: bool) -> void:
	autorotate = v


func orbit(delta_angle: float, delta_pitch: float = 0.0) -> void:
	if cube_root == null:
		return
	cube_root.rotation.y += delta_angle
	cube_root.rotation.x = clampf(cube_root.rotation.x + delta_pitch, -0.6, 0.6)


func clear() -> void:
	for c in get_children():
		if c is Node3D and c.name == "Graph":
			c.queue_free()
	node_nodes.clear()
	link_nodes.clear()


## 供探针读取
func geometry_stats() -> Dictionary:
	var cubes := 0
	var meshes := 0
	for id in node_nodes:
		var mmi: MultiMeshInstance3D = node_nodes[id]
		if mmi.multimesh != null:
			cubes += mmi.multimesh.instance_count
			meshes += 1
	for mmi2 in link_nodes:
		if mmi2.multimesh != null and mmi2.visible:
			cubes += mmi2.multimesh.instance_count
			meshes += 1
	return {"node_meshes": node_nodes.size(), "link_meshes": link_nodes.size(),
		"total_cubes": cubes, "multimesh_count": meshes,
		"camera_pos": camera.position if camera != null else Vector3.ZERO,
		"has_camera": camera != null, "is_3d": true}


## 诊断：打印材质与实例色，确认颜色链路是否通
func debug_dump() -> void:
	var first_id := ""
	for id in node_nodes:
		first_id = str(id)
		break
	if first_id == "":
		print("DBG no nodes")
		return
	var mmi: MultiMeshInstance3D = node_nodes[first_id]
	var mat: Material = mmi.material_override
	var mm := mmi.multimesh
	print("DBG material=", mat, " is_shader=", mat is ShaderMaterial)
	if mm != null:
		print("DBG use_colors=", mm.use_colors, " count=", mm.instance_count)
		if mm.instance_count > 0:
			print("DBG instance_color0=", mm.get_instance_color(0))
		var m: Mesh = mm.mesh
		if m != null:
			for si in range(m.get_surface_count()):
				var fmt: int = m.surface_get_format(si)
				print("DBG surface", si, " format=", fmt, " has_color=", (fmt & Mesh.ARRAY_FORMAT_COLOR) != 0)
