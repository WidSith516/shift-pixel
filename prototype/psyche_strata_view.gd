extends Node3D
## 分层精神图谱渲染器（strata view）：真 3D，黑底辉光，分形链接。
##
## 针对未成立的两点：
##   ① "分形感链接" → 同层符号边不再是直线串珠，而是自相似分支链：
##      主链在 42%/71% 处生出侧枝，侧枝再生子枝，长度/尺寸按几何级数衰减。
##      跨层归属边保持虚线（01DCC 的层间灰虚线），两种语言对比出层级。
##   ② "光效" → 学 B167 的视觉语言：近黑背景 + 低环境光，
##      颜色亮度全部走实例色 alpha 通道 → EMISSION，
##      激活度越高越像参考图里那颗发光的彩色点。
##
## 相机：固定 3/4 俯视，允许 ±0.62rad 偏航与 0.7–1.5 缩放。

signal node_picked(node_id: String, kind: String, label: String)

const GEO = preload("res://voxel_geometry.gd")

const CUBE_BEVEL := 0.008
const LINK_STEP := 0.034
const DOTS_PER_FAMILY := 72

var spec: Dictionary = {}
var cube_root: Node3D
var camera: Camera3D
var key_light: DirectionalLight3D
var rim_light: DirectionalLight3D
var bounce_light: DirectionalLight3D
var env: WorldEnvironment

var yaw_base := -0.16
var pitch_base := 0.16
var yaw_limit := 0.62
var user_yaw := 0.0
var zoom := 1.0
var zoom_range := Vector2(0.7, 1.5)

var node_nodes: Dictionary = {}
var link_entries: Array = []
var picked_id := ""

var _cam_center := Vector3(0.0, 0.25, 0.0)
var _cam_dist := 7.2
var _cam_radius := 2.9
var _last_vp_size := Vector2i(0, 0)

var _node_mat: ShaderMaterial = null
var _link_mat: ShaderMaterial = null
var _mesh: ArrayMesh = null

## 每人的分形规则（apply_layout 从 spec.fractal 读入）
var _step := 0.034
var _spread := 0.75
var _decay := 0.45
var _depth := 2
var _seed := 0

## 生长：0→1，按层出现（情绪场 → 防御 → 因素/行动 → 模式）
var grow_amount := 1.0
var _grow_target := 1.0


func _ready() -> void:
	set_process(true)
	_build_camera()
	_build_lights()
	_build_environment()


func _process(delta: float) -> void:
	if grow_amount < _grow_target:
		grow_amount = minf(_grow_target, grow_amount + delta * 0.8)
		_apply_growth()
	# 视口尺寸变了（折叠↔展开）→ 按新纵横比重新取景
	if camera != null:
		var vp := camera.get_viewport()
		if vp != null and vp.size != _last_vp_size:
			_last_vp_size = vp.size
			_refresh_camera()


# ───────────────────────── 相机与光 ─────────────────────────

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 40.0
	camera.near = 0.05
	camera.far = 80.0
	add_child(camera)
	camera.current = true


func _build_lights() -> void:
	# 光效主体是自发光（B167 语言），灯光只做塑形，压得很低
	key_light = DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-48.0, 30.0, 0.0)
	key_light.light_energy = 0.55
	key_light.light_color = Color("ffe0b8")
	add_child(key_light)

	rim_light = DirectionalLight3D.new()
	rim_light.rotation_degrees = Vector3(-12.0, -140.0, 0.0)
	rim_light.light_energy = 0.45
	rim_light.light_color = Color("6fa0c0")
	add_child(rim_light)

	bounce_light = DirectionalLight3D.new()
	bounce_light.rotation_degrees = Vector3(70.0, 0.0, 0.0)
	bounce_light.light_energy = 0.22
	bounce_light.light_color = Color("3d6a80")
	add_child(bounce_light)


func _build_environment() -> void:
	env = WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.012, 0.016, 0.019)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.22, 0.28, 0.34)
	e.ambient_light_energy = 0.16
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.15
	e.ssao_enabled = true
	e.ssao_radius = 0.5
	e.ssao_intensity = 1.0
	env.environment = e
	add_child(env)


func orbit(dyaw: float) -> void:
	user_yaw = clampf(user_yaw + dyaw, -yaw_limit, yaw_limit)
	_refresh_camera()


func zoom_by(factor: float) -> void:
	zoom = clampf(zoom * factor, zoom_range.x, zoom_range.y)
	_refresh_camera()


func reset_view() -> void:
	user_yaw = 0.0
	zoom = 1.0
	_refresh_camera()


func _refresh_camera() -> void:
	if camera == null:
		return
	# 按视口实际纵横比取景：竖屏（面板折叠/展开态）自动拉远，避免图谱下缘被裁
	var fov_v := deg_to_rad(maxf(camera.fov, 10.0))
	var half_v := tan(fov_v * 0.5)
	var aspect := 1.0
	var vp := camera.get_viewport()
	if vp != null and vp.size.y > 0:
		aspect = float(vp.size.x) / float(vp.size.y)
	var half_h := half_v * clampf(aspect, 0.4, 3.0)
	# 0.75：允许边缘轻微裁切——节点是小立方体，拉太远在侧边栏尺寸下几乎不可见
	var need := maxf(_cam_radius / half_v, _cam_radius / half_h) * 0.75
	var d := clampf(need, 2.0, 40.0) * clampf(zoom, 0.4, 2.4)
	var yaw := yaw_base + clampf(user_yaw, -yaw_limit, yaw_limit)
	var pitch := clampf(absf(pitch_base), 0.05, 1.45)
	var pos := _cam_center + Vector3(
		sin(yaw) * cos(pitch) * d,
		sin(pitch) * d,
		cos(yaw) * cos(pitch) * d)
	camera.position = pos
	camera.look_at_from_position(pos, _cam_center, Vector3.UP)


# ───────────────────────── 材质 ─────────────────────────

## 节点：ALBEDO=实例色，alpha 通道=激活辉光；微弱脉动让图"活着"
const NODE_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_disabled;

varying vec3 tint;
varying float glow;

void vertex() {
	tint = COLOR.rgb;
	glow = COLOR.a;
}

void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 0.82;
	METALLIC = 0.0;
	SPECULAR = 0.0;
	// 辉光 = 参考图 B167 的核心语言：黑底上自己会发光的彩色点
	float pulse = 1.0 + 0.06 * sin(TIME * 1.15 + glow * 6.2831);
	EMISSION = tint * (0.12 + 1.25 * glow * glow) * pulse;
}
"""

## 链接：alpha 辉光 + 沿世界高度缓慢流动的微弱流光
const LINK_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_disabled;

uniform float flow_gain : hint_range(0.0, 0.6) = 0.22;

varying vec3 tint;
varying float glow;
varying float world_y;

void vertex() {
	tint = COLOR.rgb;
	glow = COLOR.a;
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	ALBEDO = tint * 0.85;
	ROUGHNESS = 0.9;
	METALLIC = 0.0;
	SPECULAR = 0.0;
	float flow = 1.0 + flow_gain * sin(world_y * 7.0 - TIME * 1.6);
	EMISSION = tint * (0.06 + 0.95 * glow) * flow;
}
"""


func _node_material() -> ShaderMaterial:
	if _node_mat == null:
		var sh := Shader.new()
		sh.code = NODE_SHADER
		_node_mat = ShaderMaterial.new()
		_node_mat.shader = sh
	return _node_mat


func _link_material() -> ShaderMaterial:
	if _link_mat == null:
		var sh := Shader.new()
		sh.code = LINK_SHADER
		_link_mat = ShaderMaterial.new()
		_link_mat.shader = sh
		_link_mat.set_shader_parameter("flow_gain", 0.22)
	return _link_mat


func _cube_mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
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
	_mesh = out
	return out


# ───────────────────────── 构建 ─────────────────────────

func apply_layout(new_spec: Dictionary, animate := false) -> void:
	spec = new_spec
	clear()
	# 每个人的分形规则不同：步长/张角/衰减/深度来自 spec.fractal
	var fr: Dictionary = spec.get("fractal", {})
	_step = float(fr.get("step", LINK_STEP))
	_spread = float(fr.get("spread", 0.75))
	_decay = float(fr.get("decay", 0.45))
	_depth = int(fr.get("depth", 2))
	_seed = int(fr.get("seed", 0))
	cube_root = Node3D.new()
	cube_root.name = "Strata"
	add_child(cube_root)

	var nodes: Array = spec.get("nodes", [])
	var by_id: Dictionary = {}
	for n in nodes:
		by_id[str((n as Dictionary).get("id", ""))] = n

	for n2 in nodes:
		var nd: Dictionary = n2
		var mmi := _make_node(nd)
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
		var w: float = float(ld.get("w", 0.4))
		var kind := str(ld.get("kind", "dashed"))
		var built := _strand(pa, pb, w, kind, str(ld.get("a", "")) + ">" + str(ld.get("b", "")))
		var pts: Array = built["points"]
		var szs: Array = built["sizes"]
		var ts: Array = built["ts"]
		if pts.is_empty():
			continue
		var lit := true if not ld.has("lit") else bool(ld.get("lit"))
		# 跨层虚线：颜色沿主链从起点节点色过渡到终点节点色——
		# 休眠防御那端是灰、点亮那端显色，"过渡"本身就在讲激活状态。
		var cols: Array = []
		if kind == "dashed" or kind == "gyrus":
			var ca: Color = a.get("color", Color("70787d"))
			var cb: Color = b.get("color", Color("70787d"))
			var ga: float = float(a.get("glow", 0.3))
			var gb: float = float(b.get("glow", 0.3))
			var a_lo := 0.05 if kind == "dashed" else 0.08
			var a_hi := 0.26 if kind == "dashed" else 0.30
			for i in range(pts.size()):
				var tt: float = float(ts[i])
				var cc := ca.lerp(cb, tt)
				# 起点更暗、终点渐亮：过渡本身讲激活
				cols.append(Color(cc.r, cc.g, cc.b, a_lo + a_hi * lerpf(ga, gb, tt)))
		else:
			var col1 := _link_color(kind, w, lit)
			for i in range(pts.size()):
				cols.append(col1)
		# 体素略大于步长才连成"实线"；跨层边细；侧枝按 sizes 收细（分形的锥度）
		var cube_sz := (0.012 + 0.006 * w) if kind == "gyrus" \
			else ((0.019 + 0.011 * w) if (kind == "dashed" or kind == "suppress" or kind == "relief") \
			else (_step + 0.014 * w))
		var mmi2 := _make_link_mmi(pts, cube_sz, cols, szs)
		cube_root.add_child(mmi2)
		var thr := maxf(_tier_thr(int(a.get("tier", 2))), _tier_thr(int(b.get("tier", 2))))
		link_entries.append({"mmi": mmi2, "cube": cube_sz, "points": pts, "thr": thr,
			"kind": kind, "a": pa, "b": pb, "szs": szs, "lit": lit, "cols": cols, "ts": ts})

	_frame_camera()
	if animate:
		grow_amount = 0.0
		_grow_target = 1.0
	_apply_growth()


func _tier_thr(tier: int) -> float:
	match tier:
		1: return 0.05
		2: return 0.25
		3: return 0.55
		4: return 0.75
		5: return 0.68
		_: return 0.4


func _link_color(kind: String, w: float, lit := true) -> Color:
	var base := Color("70787d")
	match kind:
		"co": base = Color("3fae62") if lit else Color("5a646a")
		"conflict": base = Color("d84a3f") if lit else Color("5a646a")
		"suppress": base = Color("c04a44").darkened(0.18)
		"relief": base = Color("4aa06a").darkened(0.22)
		"dashed": base = Color("70787d")
	var glow := 0.10 + 0.42 * w
	if kind == "dashed":
		glow = 0.06 + 0.22 * w
	elif (kind == "co" or kind == "conflict") and not lit:
		glow = 0.05 + 0.12 * w
	return Color(base.r, base.g, base.b, glow)


func _make_node(nd: Dictionary) -> MultiMeshInstance3D:
	var pos: Vector3 = nd.get("pos", Vector3.ZERO)
	var size: float = float(nd.get("size", 0.06))
	var col: Color = nd.get("color", Color.GRAY)
	var glow: float = float(nd.get("glow", 0.3))
	var inst_col := Color(col.r, col.g, col.b, glow)

	var pts: Array = [pos]
	var sizes: Array = [size]
	var halo_from := 1 << 30
	if str(nd.get("kind", "")) == "distortion":
		# 自动思维：歪曲节点上长出的卫星小点，一条思维一个点
		var ths: Array = nd.get("thoughts", [])
		var idd := str(nd.get("id", ""))
		for ti in range(ths.size()):
			var ta := _h01(idd, ti * 5 + 1) * TAU
			var tr := 0.10 + 0.02 * _h01(idd, ti * 5 + 2)
			pts.append(pos + Vector3(cos(ta) * tr, 0.035 * float(ti % 2), sin(ta) * tr * 0.8))
			sizes.append(0.022 + 0.008 * _h01(idd, ti * 5 + 3))
	if str(nd.get("kind", "")) == "emotion":
		# B167 的散点簇：锚点周围一坨小彩点（扁平高斯，确定性抖动）
		var id := str(nd.get("id", ""))
		for i in range(DOTS_PER_FAMILY):
			var r1 := _h01(id, i * 3)
			var r2 := _h01(id, i * 3 + 1)
			var r3 := _h01(id, i * 3 + 2)
			# Box-Muller 式的双均匀近似，聚成团
			var gx := (r1 + r2 - 1.0) * 0.44
			var gz := (_h01(id, i * 7 + 3) + r3 - 1.0) * 0.36
			var gy := (_h01(id, i * 11) + _h01(id, i * 13) - 1.0) * 0.06
			pts.append(pos + Vector3(gx, gy, gz))
			sizes.append(0.021 + 0.012 * r2)
		if glow > 0.28:
			# 末端提点：点亮的情绪族锚点套一圈光环（节点着色器的脉动让它呼吸）
			halo_from = pts.size()
			var halo_n := 16
			var halo_r := 0.15 + 0.10 * glow
			for i in range(halo_n):
				var th := float(i) / float(halo_n) * TAU
				pts.append(pos + Vector3(cos(th) * halo_r, 0.0, sin(th) * halo_r * 0.7))
				sizes.append(0.026 + 0.012 * glow)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _cube_mesh()
	mm.instance_count = pts.size()
	for i in range(pts.size()):
		var s: float = sizes[i]
		mm.set_instance_transform(i, Transform3D(
			Basis.IDENTITY.scaled(Vector3(s, s, s)), pts[i]))
		var a := inst_col.a if (i == 0 or i >= halo_from) \
			else clampf(inst_col.a * (0.55 + 0.5 * _h01(str(nd.get("id", "")), i)), 0.05, 1.0)
		mm.set_instance_color(i, Color(col.r, col.g, col.b, a))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _node_material()
	mmi.custom_aabb = AABB(Vector3(-8, -8, -8), Vector3(16, 16, 16))
	mmi.extra_cull_margin = 4.0
	mmi.name = "N_" + str(nd.get("id", ""))
	mmi.set_meta("node_id", str(nd.get("id", "")))
	mmi.set_meta("kind", str(nd.get("kind", "")))
	mmi.set_meta("label", str(nd.get("label", "")))
	mmi.set_meta("base_pos", pos)
	mmi.set_meta("size", size)
	mmi.set_meta("pts", pts)
	mmi.set_meta("sizes", sizes)
	mmi.set_meta("color", inst_col)
	return mmi


## 分形链 v3：主链 + **螺旋旋转侧枝**（方位角随主链参数 t 绕轴旋转）。
## 跨层 dashed 不再死板灰跳珠：跳珠 + 螺旋小枝 + 端点色渐变（在 apply_layout 上色），
## "过渡"既是几何的（旋转）也是颜色的（起点色 → 终点色）。
## 返回 {"points": [Vector3], "sizes": [宽度系数], "ts": [主链参数 0..1]}。
func _strand(a: Vector3, b: Vector3, w: float, kind: String, id: String) -> Dictionary:
	var pts: Array = []
	var szs: Array = []
	var ts: Array = []
	var seg := a.distance_to(b)
	var steps := maxi(2, int(seg / _step))
	var dir := (b - a).normalized()
	var perp := dir.cross(Vector3.UP)
	if perp.length() < 0.15:
		perp = dir.cross(Vector3.RIGHT)
	perp = perp.normalized()
	var binorm := dir.cross(perp).normalized()
	if kind == "gyrus":
		# 沟回带：横向蜿蜒 2~3 叶 + 纵向起伏，三排体素成"带"——
		# 深层（歪曲↔防御↔情绪）的连接组织，像皮层表面，不是直线
		var lobes := 2 + int(_h01(id, 2) * 2.0)
		var amp := 0.045 + 0.035 * w
		var bump := 0.028 + 0.02 * _h01(id, 4)
		var ph := _h01(id, 6) * TAU
		var steps2 := maxi(6, int(seg / (_step * 0.9)))
		var bw := 0.014 + 0.008 * w
		for s2 in range(steps2 + 1):
			var t3 := float(s2) / float(steps2)
			var env := sin(PI * t3)
			var lateral := amp * sin(TAU * float(lobes) * t3 + ph) * env
			var vert := bump * sin(TAU * float(lobes) * t3 * 0.7 + ph * 1.3) * env
			var mid := a.lerp(b, t3) + perp * lateral + binorm * vert
			for row in range(3):
				pts.append(mid + perp * ((float(row) - 1.0) * bw))
				szs.append(1.0)
				ts.append(t3)
		return {"points": pts, "sizes": szs, "ts": ts}
	var dash := kind == "dashed"
	for s in range(steps + 1):
		if dash and (s % 2) == 1:
			continue
		var t := float(s) / float(steps)
		pts.append(a.lerp(b, t))
		szs.append(1.0)
		ts.append(t)
	if kind in ["suppress", "relief"]:
		return {"points": pts, "sizes": szs, "ts": ts}
	# 侧枝锚点：虚线 2 个（0.34/0.68，少而清楚），符号边 2 个（0.42/0.71）
	var anchors: Array = [0.34, 0.68] if dash else [0.42, 0.71]
	var spin := 0.9 if dash else 0.55
	for bi in range(anchors.size()):
		var t2 := float(anchors[bi])
		var base := a.lerp(b, t2)
		# 螺旋：侧枝的"出枝方位"绕主链连续旋转
		var phi := t2 * TAU * spin + _h01(id, bi) * TAU
		var side_dir := perp * cos(phi) + binorm * sin(phi)
		var theta := (0.8 + 0.35 * _h01(id, bi + 5)) if dash \
			else _spread * (0.75 + 0.5 * _h01(id, bi + 9))
		var cdir := (dir * cos(theta) + side_dir * sin(theta)).normalized()
		var blen: float = (0.055 + 0.05 * w) * clampf(seg / 1.0, 0.7, 1.4) if dash \
			else (0.14 + 0.24 * w) * clampf(seg / 1.8, 0.5, 1.25)
		var child := _sub_strand(base, cdir, blen, 1 if dash else _depth,
			id + "b%d" % bi, t2, 0.85 if dash else _decay)
		for j in range((child["points"] as Array).size()):
			pts.append((child["points"] as Array)[j])
			szs.append((child["sizes"] as Array)[j])
			ts.append(t2)
	return {"points": pts, "sizes": szs, "ts": ts}


func _sub_strand(origin: Vector3, dir: Vector3, length: float, depth: int,
		id: String, t_main: float, scale: float) -> Dictionary:
	var pts: Array = []
	var szs: Array = []
	var ts: Array = []
	if depth <= 0 or length < 0.04:
		return {"points": pts, "sizes": szs, "ts": ts}
	var steps := maxi(2, int(length / (_step * 0.85)))
	for s in range(1, steps + 1):
		pts.append(origin + dir * (length * float(s) / float(steps)))
		szs.append(scale)
		ts.append(t_main)
	if depth > 1:
		var perp := dir.cross(Vector3.UP)
		if perp.length() < 0.15:
			perp = dir.cross(Vector3.RIGHT)
		perp = perp.normalized()
		var binorm := dir.cross(perp).normalized()
		for gi in range(2):
			var base := origin + dir * (length * 0.55)
			var phi := t_main * TAU * 0.55 + _h01(id, gi + 3) * TAU
			var side_dir := perp * cos(phi) + binorm * sin(phi)
			var theta := _spread * (1.0 + 0.5 * _h01(id, gi + 17))
			var cdir := (dir * cos(theta) + side_dir * sin(theta)).normalized()
			var g := _sub_strand(base, cdir, length * _decay, depth - 1,
				id + "g%d" % gi, t_main, scale * _decay)
			for j in range((g["points"] as Array).size()):
				pts.append((g["points"] as Array)[j])
				szs.append((g["sizes"] as Array)[j])
				ts.append(t_main)
	return {"points": pts, "sizes": szs, "ts": ts}


func _h01(id: String, i: int) -> float:
	return fposmod(float(absi(hash(str(_seed) + "|" + id + "|" + str(i)))), 1000.0) / 1000.0


func _make_link_mmi(points: Array, cube_size: float, cols: Array, szs: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _cube_mesh()
	mm.instance_count = points.size()
	for i in range(points.size()):
		var f := float(szs[i]) if i < szs.size() else 1.0
		var s := cube_size * f
		mm.set_instance_transform(i, Transform3D(
			Basis.IDENTITY.scaled(Vector3(s, s, s)), points[i]))
		mm.set_instance_color(i, cols[i] if i < cols.size() else Color(0.5, 0.5, 0.5, 0.2))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _link_material()
	mmi.custom_aabb = AABB(Vector3(-8, -8, -8), Vector3(16, 16, 16))
	mmi.extra_cull_margin = 4.0
	mmi.set_meta("points", points)
	return mmi


func _frame_camera() -> void:
	var nodes: Array = spec.get("nodes", [])
	if nodes.is_empty():
		_refresh_camera()
		return
	var lo := Vector3(9, 9, 9)
	var hi := Vector3(-9, -9, -9)
	for n in nodes:
		var p: Vector3 = (n as Dictionary).get("pos", Vector3.ZERO)
		lo = Vector3(minf(lo.x, p.x), minf(lo.y, p.y), minf(lo.z, p.z))
		hi = Vector3(maxf(hi.x, p.x), maxf(hi.y, p.y), maxf(hi.z, p.z))
	_cam_center = (lo + hi) * 0.5
	_cam_radius = maxf(2.1, (hi - lo).length() * 0.5)
	_cam_dist = maxf(4.2, (hi - lo).length() * 1.02)
	_refresh_camera()


# ───────────────────────── 生长 ─────────────────────────

func set_growth(v: float) -> void:
	_grow_target = clampf(v, 0.0, 1.0)
	grow_amount = _grow_target
	_apply_growth()


func _apply_growth() -> void:
	if cube_root == null:
		return
	grow_amount = clampf(grow_amount, 0.0, 1.0)
	var nodes: Array = spec.get("nodes", [])
	for n in nodes:
		var nd: Dictionary = n
		var id := str(nd.get("id", ""))
		if not node_nodes.has(id):
			continue
		var mmi: MultiMeshInstance3D = node_nodes[id]
		if mmi.multimesh == null:
			continue
		var thr := _tier_thr(int(nd.get("tier", 2)))
		var local := 0.0 if grow_amount <= thr \
			else clampf((grow_amount - thr) / maxf(1.0 - thr, 0.02), 0.0, 1.0)
		var pts: Array = mmi.get_meta("pts", [])
		var sizes: Array = mmi.get_meta("sizes", [])
		mmi.visible = local > 0.02
		var f := 0.30 + 0.70 * local
		for i in range(mini(pts.size(), mmi.multimesh.instance_count)):
			var s: float = float(sizes[i]) * f
			mmi.multimesh.set_instance_transform(i, Transform3D(
				Basis.IDENTITY.scaled(Vector3(s, s, s)), pts[i]))
	for entry in link_entries:
		var mmi2: MultiMeshInstance3D = entry["mmi"]
		var pts2: Array = entry["points"]
		var cs: float = entry["cube"]
		var szs2: Array = entry.get("szs", [])
		var thr2: float = entry["thr"]
		var local2 := 0.0 if grow_amount <= thr2 \
			else clampf((grow_amount - thr2) / maxf(1.0 - thr2, 0.02), 0.0, 1.0)
		var n := int(round(float(pts2.size()) * local2))
		mmi2.visible = n > 0
		mmi2.multimesh.instance_count = maxi(1, mini(n, pts2.size()))
		if n > 0:
			for i in range(mini(n, pts2.size())):
				var f := float(szs2[i]) if i < szs2.size() else 1.0
				var s := cs * f
				mmi2.multimesh.set_instance_transform(i, Transform3D(
					Basis.IDENTITY.scaled(Vector3(s, s, s)), pts2[i]))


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
		orbit((event as InputEventMouseMotion).relative.x * 0.004)


func _try_pick(screen_pos: Vector2) -> void:
	if camera == null:
		return
	var best_id := ""
	var best_label := ""
	var best_kind := ""
	var best_d := 999.0
	for id in node_nodes:
		var mmi: MultiMeshInstance3D = node_nodes[id]
		if mmi.multimesh == null or mmi.multimesh.instance_count == 0 or not mmi.visible:
			continue
		var xf: Transform3D = mmi.multimesh.get_instance_transform(0)
		var world := mmi.global_transform * xf.origin
		if camera.is_position_behind(world):
			continue
		var sp := camera.unproject_position(world)
		var d := sp.distance_to(screen_pos)
		var s2 := camera.unproject_position(world + Vector3(0.06, 0, 0))
		var hit := maxf(9.0, s2.distance_to(sp))
		if d < hit and d < best_d:
			best_d = d
			best_id = str(id)
			best_label = str(mmi.get_meta("label", ""))
			best_kind = str(mmi.get_meta("kind", ""))
	if best_id != "":
		picked_id = best_id
		_highlight(best_id)
		node_picked.emit(best_id, best_kind, best_label)


func _highlight(node_id: String) -> void:
	# 上一个选中恢复原色；当前选中的锚点提亮（只动 instance 0，散点不动）
	for id in node_nodes:
		var mmi: MultiMeshInstance3D = node_nodes[id]
		if mmi.multimesh == null or mmi.multimesh.instance_count == 0:
			continue
		var base_col: Color = mmi.get_meta("color", Color(1, 1, 1, 0.3))
		if str(id) == node_id:
			mmi.multimesh.set_instance_color(0, Color(
				minf(base_col.r * 1.6, 1.0), minf(base_col.g * 1.6, 1.0),
				minf(base_col.b * 1.6, 1.0), minf(base_col.a + 0.45, 1.0)))
		else:
			mmi.multimesh.set_instance_color(0, base_col)


func clear() -> void:
	for c in get_children():
		if c is Node3D and c.name == "Strata":
			c.queue_free()
	node_nodes.clear()
	link_entries.clear()
	picked_id = ""


func geometry_stats() -> Dictionary:
	var cubes := 0
	for id in node_nodes:
		var mmi: MultiMeshInstance3D = node_nodes[id]
		if mmi.multimesh != null:
			cubes += mmi.multimesh.instance_count
	for e in link_entries:
		var m2: MultiMeshInstance3D = e["mmi"]
		if m2.multimesh != null:
			cubes += m2.multimesh.instance_count
	var kinds := {}
	for n in spec.get("nodes", []):
		kinds[str((n as Dictionary).get("kind", ""))] = int(kinds.get(str((n as Dictionary).get("kind", "")), 0)) + 1
	var link_kinds := {}
	for l in spec.get("links", []):
		link_kinds[str((l as Dictionary).get("kind", ""))] = int(link_kinds.get(str((l as Dictionary).get("kind", "")), 0)) + 1
	return {"nodes": node_nodes.size(), "links": link_entries.size(), "cubes": cubes,
		"node_kinds": kinds, "link_kinds": link_kinds,
		"has_camera": camera != null, "yaw_limit": yaw_limit,
		"layout": spec.get("stats", {}).get("layout", "")}
