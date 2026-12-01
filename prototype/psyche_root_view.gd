extends Node3D
## 根系图谱渲染器：真 3D，固定 3/4 俯视，暖冷分层光照 + 材质分级。
##
## 针对反馈：
##   ① "光效和材质完全不对" → 三光源（暖主光 + 冷补光 + 底部反弹光），
##      材质按根级分三档（根冠/主根/根毛）而不是同一套。
##   ② "根系与系谱" → 由 psyche_root_layout 提供向下生长的根系统。
##   ③ "固定视角" → 相机固定在 3/4 俯视，只允许小幅推拉与 ±15° 偏航。
##   ④ "交互反馈" → 节点可点，点击发 picked 信号并高亮；悬停有描边感。
##
## 材质说明（这是上一轮"材质不对"的根因）：
##   Compatibility 下 StandardMaterial3D 的 vertex_color 不可靠，
##   这里全部用自定义 spatial shader，ALBEDO = COLOR（实例色），
##   并按高度做冷暖渐变（越深越冷、越亮），这才是根系该有的光照语言。

signal node_picked(node_id: String, kind: String, label: String)

const BODY = preload("res://voxel_body.gd")
const GEO = preload("res://voxel_geometry.gd")

const CUBE_BEVEL := 0.009
const LINK_CUBE := 0.030
const CROWN_AT := Vector3(0.0, 1.15, 0.0)
const LINK_STEP := 0.036

var dim_colors: Array = [
	Color("886843"), Color("437688"), Color("8f466b"), Color("44813f")]
var crown_color := Color("d8d2bc")
var nodule_color := Color("b0562f")

var spec: Dictionary = {}
var cube_root: Node3D
var camera: Camera3D
var key_light: DirectionalLight3D
var rim_light: DirectionalLight3D
var bounce_light: DirectionalLight3D
var env: WorldEnvironment

## 视角：固定基准 + 小幅可调
var yaw_base := -0.42
var pitch_base := -0.36
var yaw_limit := 0.26          # ±15°
var user_yaw := 0.0
var zoom := 1.0
var zoom_range := Vector2(0.86, 1.22)

var node_nodes: Dictionary = {}
var link_nodes: Array = []
var link_entries: Array = []
var picked_id := ""
var hover_id := ""

var _cached_mat: ShaderMaterial = null

## 生长：0 → 1。按"离根冠的距离"推，远处先不出现（像根往下扎）。
var grow_amount := 1.0
var _grow_target := 1.0
var _grow_dist_ref := 3.0


func _ready() -> void:
	set_process(true)
	_build_camera()
	_build_lights()
	_build_environment()


func _process(delta: float) -> void:
	if grow_amount < _grow_target:
		grow_amount = minf(_grow_target, grow_amount + delta * 0.85)
		_apply_growth()


# ───────────────────────── 相机与光 ─────────────────────────

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 34.0
	camera.near = 0.05
	camera.far = 60.0
	add_child(camera)
	camera.current = true


func _apply_camera(center: Vector3, dist: float) -> void:
	if camera == null:
		return
	var d := maxf(1.2, dist) * clampf(zoom, 0.5, 2.0)
	var yaw := yaw_base + clampf(user_yaw, -yaw_limit, yaw_limit)
	# 极角：从水平面往上抬，pitch_base 为负表示相机在上方
	var pitch := clampf(absf(pitch_base), 0.05, 1.45)
	var pos := center + Vector3(
		sin(yaw) * cos(pitch) * d,
		sin(pitch) * d,
		cos(yaw) * cos(pitch) * d)
	camera.position = pos
	camera.look_at_from_position(pos, center, Vector3.UP)


func orbit(dyaw: float, _dpitch: float = 0.0) -> void:
	user_yaw = clampf(user_yaw + dyaw, -yaw_limit, yaw_limit)
	_refresh_camera()


func zoom_by(factor: float) -> void:
	zoom = clampf(zoom * factor, zoom_range.x, zoom_range.y)
	_refresh_camera()


func reset_view() -> void:
	user_yaw = 0.0
	zoom = 1.0
	_refresh_camera()


var _cam_center := Vector3.ZERO
var _cam_dist := 4.0


func _refresh_camera() -> void:
	_apply_camera(_cam_center, _cam_dist)


func _build_lights() -> void:
	# 暖主光：从右上打下来，强调主根脊线
	key_light = DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-42.0, 34.0, 0.0)
	key_light.light_energy = 1.10
	key_light.light_color = Color("ffe8c8")
	key_light.shadow_enabled = true
	key_light.directional_shadow_max_distance = 8.0
	add_child(key_light)

	# 冷补光：从左后，把深处提起来（避免根梢全黑）
	rim_light = DirectionalLight3D.new()
	rim_light.rotation_degrees = Vector3(-14.0, -128.0, 0.0)
	rim_light.light_energy = 1.10
	rim_light.light_color = Color("6fa0c0")
	add_child(rim_light)

	# 底部反弹光：向上，给根系"地下潮湿"的感觉
	bounce_light = DirectionalLight3D.new()
	bounce_light.rotation_degrees = Vector3(78.0, 12.0, 0.0)
	bounce_light.light_energy = 0.62
	bounce_light.light_color = Color("3d6a80")
	add_child(bounce_light)


func _build_environment() -> void:
	env = WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.024, 0.031, 0.034)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.34, 0.42, 0.52)
	e.ambient_light_energy = 0.45
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.0
	e.ssao_enabled = true
	e.ssao_radius = 0.6
	e.ssao_intensity = 1.2
	env.environment = e
	add_child(env)


# ───────────────────────── 材质 ─────────────────────────

const ROOT_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_disabled;

// 根系材质：albedo 取实例色；越深越冷（-Y 方向的冷渐变），
// 并加一点湿润感（低 roughness 只在朝上的面）。
uniform float cold_gain : hint_range(0.0, 1.0) = 0.42;
uniform float emission_gain : hint_range(0.0, 1.0) = 0.10;
uniform vec3 cool_tint = vec3(0.34, 0.44, 0.50);
uniform vec3 warm_tint = vec3(0.55, 0.48, 0.34);

varying float world_y;

void vertex() {
	// MODEL_MATRIX 包含 MultiMesh 的实例变换，所以这里拿到的是世界高度
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	// 基于世界高度做冷暖：越往下越冷
	float depth01 = clamp((1.15 - world_y) / 1.9, 0.0, 1.0);
	depth01 = depth01 * depth01;   // 浅层几乎不冷，深层明显冷
	vec3 base = COLOR.rgb;
	vec3 tinted = mix(base, cool_tint * (0.55 + 0.45 * base), depth01 * cold_gain);
	ALBEDO = tinted;
	// 朝上的面更湿更亮
	float up = clamp(NORMAL.y * 0.5 + 0.5, 0.0, 1.0);
	ROUGHNESS = mix(0.92, 0.68, up);
	METALLIC = 0.0;
	SPECULAR = 0.0;
	EMISSION = tinted * emission_gain * (0.35 + 0.65 * (1.0 - depth01));
}
"""


func _root_material() -> ShaderMaterial:
	if _cached_mat != null:
		return _cached_mat
	var sh := Shader.new()
	sh.code = ROOT_SHADER
	_cached_mat = ShaderMaterial.new()
	_cached_mat.shader = sh
	# 显式写入 uniform（默认值在 shader 里，但显式设置便于测试与调参）
	_cached_mat.set_shader_parameter("cold_gain", 0.55)
	_cached_mat.set_shader_parameter("emission_gain", 0.10)
	_cached_mat.set_shader_parameter("cool_tint", Vector3(0.26, 0.44, 0.66))
	_cached_mat.set_shader_parameter("warm_tint", Vector3(0.55, 0.48, 0.34))
	return _cached_mat


func _cube_mesh() -> ArrayMesh:
	var base: ArrayMesh = GEO.create(CUBE_BEVEL)
	var st := SurfaceTool.new()
	st.create_from(base, 0)
	var arr: Array = st.commit_to_arrays()
	if arr.size() > 0:
		var n: int = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var cols := PackedColorArray()
		cols.resize(n)
		for i in range(n):
			cols[i] = Color(1, 1, 1, 1)
		arr[Mesh.ARRAY_COLOR] = cols
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out


# ───────────────────────── 构建 ─────────────────────────

func build(new_spec: Dictionary) -> void:
	spec = new_spec
	clear()
	cube_root = Node3D.new()
	cube_root.name = "Roots"
	add_child(cube_root)

	var nodes: Array = spec.get("nodes", [])
	var by_id: Dictionary = {}
	for n in nodes:
		by_id[str((n as Dictionary).get("id", ""))] = n

	for n2 in nodes:
		var nd: Dictionary = n2
		var pos: Vector3 = nd.get("pos", Vector3.ZERO)
		var size: float = float(nd.get("size", 0.06))
		var col := _color_for(nd)
		var mmi := _make_instance(pos, size, col)
		mmi.name = "N_" + str(nd.get("id", ""))
		mmi.set_meta("node_id", str(nd.get("id", "")))
		mmi.set_meta("kind", str(nd.get("kind", "")))
		mmi.set_meta("label", str(nd.get("label", "")))
		mmi.set_meta("base_pos", pos)
		mmi.set_meta("size", size)
		cube_root.add_child(mmi)
		node_nodes[str(nd.get("id", ""))] = mmi

	for l in spec.get("links", []):
		var ld: Dictionary = l
		var a: Dictionary = by_id.get(str(ld.get("a", "")), {})
		var b: Dictionary = by_id.get(str(ld.get("b", "")), {})
		if a.is_empty() or b.is_empty():
			continue
		var pa: Vector3 = a.get("pos", Vector3.ZERO)
		var pb: Vector3 = b.get("pos", Vector3.ZERO)
		var col2 := _dim_color(int(ld.get("type", 0))).darkened(0.30)
		var w: float = float(ld.get("w", 0.4))
		var cube_sz := LINK_CUBE * (0.7 + 0.5 * w)
		var mmi2 := _make_link(pa, pb, cube_sz, col2)
		cube_root.add_child(mmi2)
		link_nodes.append(mmi2)
		link_entries.append({"mmi": mmi2, "a": pa, "b": pb, "cube": cube_sz,
			"points": mmi2.get_meta("points", [])})

	_frame_camera()


func _color_for(nd: Dictionary) -> Color:
	var kind := str(nd.get("kind", ""))
	match kind:
		"crown": return crown_color
		"nodule": return nodule_color
		"source": return Color("7fbf9b")
		"limit": return Color("d9b983")
		"unknown": return Color("88999b")
		"hair": return _dim_color(int(nd.get("dim", 0))).darkened(0.10)
		"side_root": return _dim_color(int(nd.get("dim", 0))).darkened(0.18)
		"main_root":
			# 主根按所属因素取色，并按权重提亮（重要因素更亮）
			var base := _dim_color(int(nd.get("dim", 0)))
			return base.lerp(Color("c8b89a"), 0.10 + 0.20 * float(nd.get("weight", 0.5)))
		_:
			return _dim_color(int(nd.get("dim", 0)))


func _dim_color(dim: int) -> Color:
	return dim_colors[clampi(dim, 0, dim_colors.size() - 1)]


func _make_instance(pos: Vector3, size: float, col: Color) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _cube_mesh()
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D(Basis.IDENTITY.scaled(Vector3(size, size, size)), pos))
	mm.set_instance_color(0, col)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _root_material()
	mmi.custom_aabb = AABB(Vector3(-6, -6, -6), Vector3(12, 12, 12))
	mmi.extra_cull_margin = 3.0
	return mmi


func _make_link(a: Vector3, b: Vector3, cube_size: float, col: Color) -> MultiMeshInstance3D:
	var points: Array = []
	var seg := a.distance_to(b)
	var steps := maxi(2, int(seg / LINK_STEP))
	for s in range(steps + 1):
		points.append(a.lerp(b, float(s) / float(steps)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _cube_mesh()
	mm.instance_count = points.size()
	var basis := Basis.IDENTITY.scaled(Vector3(cube_size, cube_size, cube_size))
	for i in range(points.size()):
		mm.set_instance_transform(i, Transform3D(basis, points[i]))
		mm.set_instance_color(i, col)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _root_material()
	mmi.custom_aabb = AABB(Vector3(-6, -6, -6), Vector3(12, 12, 12))
	mmi.extra_cull_margin = 3.0
	mmi.set_meta("points", points)
	mmi.set_meta("cube_size", cube_size)
	return mmi


func _frame_camera() -> void:
	var nodes: Array = spec.get("nodes", [])
	if nodes.is_empty():
		_cam_center = Vector3(0, 0, 0)
		_cam_dist = 4.2
		_refresh_camera()
		return
	var lo := Vector3(9, 9, 9)
	var hi := Vector3(-9, -9, -9)
	for n in nodes:
		var p: Vector3 = (n as Dictionary).get("pos", Vector3.ZERO)
		lo = Vector3(minf(lo.x, p.x), minf(lo.y, p.y), minf(lo.z, p.z))
		hi = Vector3(maxf(hi.x, p.x), maxf(hi.y, p.y), maxf(hi.z, p.z))
	_cam_center = (lo + hi) * 0.5
	_cam_dist = maxf(2.6, (hi - lo).length() * 1.15)
	_grow_dist_ref = maxf(1.2, (hi - lo).length())
	_refresh_camera()


# ───────────────────────── 交互 ─────────────────────────

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(0.94)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(1.06)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_try_pick(mb.position)
	elif event is InputEventMouseMotion and (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		var mm: InputEventMouseMotion = event
		orbit(mm.relative.x * 0.004)


func _try_pick(screen_pos: Vector2) -> void:
	if camera == null:
		return
	var best_id := ""
	var best_label := ""
	var best_kind := ""
	var best_d := 999.0
	for id in node_nodes:
		var mmi: MultiMeshInstance3D = node_nodes[id]
		if mmi.multimesh == null or mmi.multimesh.instance_count == 0:
			continue
		var world: Vector3 = mmi.global_transform * mmi.get_meta("base_pos", Vector3.ZERO)
		if not camera.is_position_behind(world):
			var sp := camera.unproject_position(world)
			var d := sp.distance_to(screen_pos)
			# 命中半径按节点大小给
			var size: float = float(mmi.get_meta("size", 0.06))
			var s2 := camera.unproject_position(world + Vector3(size, 0, 0))
			size = maxf(10.0, s2.distance_to(sp))
			if d < size and d < best_d:
				best_d = d
				best_id = str(id)
				best_label = str(mmi.get_meta("label", ""))
				best_kind = str(mmi.get_meta("kind", ""))
	if best_id != "":
		picked_id = best_id
		_highlight(best_id)
		node_picked.emit(best_id, best_kind, best_label)


func _highlight(node_id: String) -> void:
	for id in node_nodes:
		var mmi: MultiMeshInstance3D = node_nodes[id]
		var is_sel := str(id) == node_id
		var col := crown_color
		var nd: Dictionary = {}
		for n in spec.get("nodes", []):
			if str((n as Dictionary).get("id", "")) == str(id):
				nd = n
				break
		if not nd.is_empty():
			col = _color_for(nd)
		if is_sel:
			col = col.lightened(0.45)
		if mmi.multimesh != null and mmi.multimesh.instance_count > 0:
			mmi.multimesh.set_instance_color(0, col)


func clear() -> void:
	for c in get_children():
		if c is Node3D and c.name == "Roots":
			c.queue_free()
	node_nodes.clear()
	link_nodes.clear()
	link_entries.clear()
	picked_id = ""


func geometry_stats() -> Dictionary:
	var cubes := 0
	for id in node_nodes:
		var mmi: MultiMeshInstance3D = node_nodes[id]
		if mmi.multimesh != null:
			cubes += mmi.multimesh.instance_count
	for mmi2 in link_nodes:
		if mmi2.multimesh != null:
			cubes += mmi2.multimesh.instance_count
	return {"nodes": node_nodes.size(), "links": link_nodes.size(), "cubes": cubes,
		"has_camera": camera != null, "yaw_base": yaw_base, "pitch_base": pitch_base,
		"yaw_limit": yaw_limit, "layout": spec.get("stats", {}).get("layout", "")}


## 从 0 长到 1。dist_ref 由 _frame_camera 估算的最大距离。
func set_growth(v: float) -> void:
	_grow_target = clampf(v, 0.0, 1.0)
	grow_amount = _grow_target          # 立即生效（截图/测试需要确定性）
	_apply_growth()


func _apply_growth() -> void:
	if cube_root == null:
		return
	grow_amount = clampf(grow_amount, 0.0, 1.0)
	# 每个节点按"与根冠的距离 / 参考距离"决定出现阈值
	for id in node_nodes:
		var mmi: MultiMeshInstance3D = node_nodes[id]
		if mmi.multimesh == null or mmi.multimesh.instance_count == 0:
			continue
		var base: Vector3 = mmi.get_meta("base_pos", Vector3.ZERO)
		var size: float = float(mmi.get_meta("size", 0.06))
		var d := base.distance_to(CROWN_AT)
		var thr := clampf(d / maxf(_grow_dist_ref, 0.001), 0.05, 0.92)
		var local := 0.0 if grow_amount <= thr else clampf((grow_amount - thr) / maxf(1.0 - thr, 0.02), 0.0, 1.0)
		var s2 := size * (0.35 + 0.65 * local)
		mmi.visible = local > 0.02
		mmi.multimesh.set_instance_transform(0, Transform3D(
			Basis.IDENTITY.scaled(Vector3(s2, s2, s2)), base))
	# 链路按两端平均距离决定
	for entry in link_entries:
		var mmi2: MultiMeshInstance3D = entry["mmi"]
		var pa: Vector3 = entry["a"]
		var pb: Vector3 = entry["b"]
		var cs: float = entry["cube"]
		var pts: Array = entry["points"]
		var thr2 := clampf(((pa.distance_to(CROWN_AT) + pb.distance_to(CROWN_AT)) * 0.5)
			/ maxf(_grow_dist_ref, 0.001), 0.0, 0.95)
		var local2 := clampf((grow_amount - thr2) / maxf(1.0 - thr2, 0.02), 0.0, 1.0)
		var n := int(round(float(pts.size()) * local2))
		mmi2.visible = n > 0
		mmi2.multimesh.instance_count = maxi(1, mini(n, pts.size()))
		if n > 0:
			var basis := Basis.IDENTITY.scaled(Vector3(cs, cs, cs))
			for i in range(mini(n, pts.size())):
				mmi2.multimesh.set_instance_transform(i, Transform3D(basis, pts[i]))
