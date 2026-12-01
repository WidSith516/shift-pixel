extends Control
## 精神分析分形视图：Shader 驱动，数据驱动。
##
## 之前的实现是 _draw() 里递归画线（最多几百条 draw_line），
## 既慢又没有"规则"——线宽、衰减、遮挡全是一次性手感，调不动。
## 现在改成一份真正的 shader 规则（shaders/psyche_fractal.gdshader）：
##   折叠扇区数 / 丝宽 / 层级衰减 / 节点密度 / 遮挡割裂，全部由 uniform 控制。
##
## 本节点的职责：
##   1. 持有 ShaderMaterial，按数据把 uniform 推上去
##   2. 在上面叠一层克制的交互标记（选中枝的高亮环），不用 _draw 画整张图

const SHADER_PATH := "res://shaders/psyche_graph_voxel.gdshader"
const SPEC = preload("res://psyche_graph_spec.gd")
const PALETTE_PATH := "res://data/reference_palette.json"

var shader_material: ShaderMaterial
var _rect: ColorRect
var _markers: Control
var _marker_points: Array = []
var _pulse: float = 0.0

var dim_colors: Array = [
	Color("886843"), Color("437688"), Color("8f466b"), Color("44813f")]
var depth_mix := 0.55
var grid_cells := 26.0
var nucleus_kind := 0        # 0 记忆 / 1 防御 / 2 冲动 / 3 关系
var valence := 0.0           # -1 压抑 … +1 稳定
var arousal := 0.5           # 唤起
var region := Vector4(0.5, 0.5, 0.5, 0.5)   # 四区激活（记忆/防御/冲动/关系）
var seed_value := 0.0
var growth := 0.0            # 从 0 长到 1
var _growth_target := 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader: Shader = load(SHADER_PATH)
	if shader == null:
		push_error("psyche_fractal: shader 未找到 " + SHADER_PATH)
		return
	shader_material = ShaderMaterial.new()
	shader_material.shader = shader

	_rect = ColorRect.new()
	_rect.material = shader_material
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_rect)

	_load_palette()
	_markers = Control.new()
	_markers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_markers.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_markers.draw.connect(_draw_markers)
	add_child(_markers)

	set_process(true)


func _process(delta: float) -> void:
	# 生长：约 1.1 秒长满，看得见"在长"
	if shader_material != null and growth < _growth_target:
		growth = minf(_growth_target, growth + delta * 0.9)
		shader_material.set_shader_parameter("growth", growth)
	if _marker_points.is_empty():
		return
	_pulse += delta
	_markers.queue_redraw()


## 从 reference_palette.json 读四维度色相族（参考图提取的"色彩气质"维度）。
## 读不到就用内置兜底，绝不让界面因为缺文件变白。
func _load_palette() -> void:
	var path := ProjectSettings.globalize_path(PALETTE_PATH)
	var raw := ""
	if FileAccess.file_exists(PALETTE_PATH):
		raw = FileAccess.get_file_as_string(PALETTE_PATH)
	elif FileAccess.file_exists(path):
		raw = FileAccess.get_file_as_string(path)
	if raw == "":
		return
	var parsed = JSON.parse_string(raw)
	if not parsed is Dictionary:
		return
	var dims: Dictionary = (parsed as Dictionary).get("dimensions", {})
	for key in ["memory", "defense", "impulse", "relation"]:
		if not dims.has(key):
			continue
		var hex := str(((dims[key] as Dictionary).get("hue_family", {}) as Dictionary).get("hex", ""))
		if hex.begins_with("#") and hex.length() == 7:
			dim_colors[_dim_index(key)] = Color(hex)
	if shader_material != null:
		_push_colors()

func _dim_index(key: String) -> int:
	match key:
		"memory": return 0
		"defense": return 1
		"impulse": return 2
		_: return 3

func _push_colors() -> void:
	if shader_material == null:
		return
	shader_material.set_shader_parameter("dim_memory", dim_colors[0])
	shader_material.set_shader_parameter("dim_defense", dim_colors[1])
	shader_material.set_shader_parameter("dim_impulse", dim_colors[2])
	shader_material.set_shader_parameter("dim_relation", dim_colors[3])
	shader_material.set_shader_parameter("depth_mix", depth_mix)
	shader_material.set_shader_parameter("grid_cells", grid_cells)

## 用规则系统算出图，再推给 shader。
## spec: {nodes:[{id,x,y,dim,r,w}], links:[{a,b,type,w,corner}], stats}
func apply_graph(spec: Dictionary) -> void:
	if shader_material == null:
		return
	var nodes: Array = spec.get("nodes", [])
	var links: Array = spec.get("links", [])
	var nd: Array = []
	var ndep: Array = []
	var nl: Array = []
	var nm: Array = []

	var by_id: Dictionary = {}
	for n in nodes:
		by_id[str((n as Dictionary).get("id", ""))] = n
	for i in range(20):
		if i < nodes.size():
			var n2: Dictionary = nodes[i]
			# 用投影后的屏幕坐标 sx/sy；没有就退回 x/y
			var sx: float = float(n2.get("sx", n2.get("x", 0.5)))
			var sy: float = float(n2.get("sy", n2.get("y", 0.5)))
			nd.append(Vector4(sx, sy, float(int(n2.get("dim", 0))), float(n2.get("r", 0.02))))
			ndep.append(Vector4(float(n2.get("z", 0.0)), float(n2.get("depth", 0.0)),
				float(_kind_id(str(n2.get("kind", "")))), 0.0))
		else:
			nd.append(Vector4(0.5, 0.5, 0.0, 0.0))
			ndep.append(Vector4(0.0, 1.0, 0.0, 0.0))
	for i in range(32):
		if i < links.size():
			var l: Dictionary = links[i]
			var a: Dictionary = by_id.get(str(l.get("a", "")), {})
			var b: Dictionary = by_id.get(str(l.get("b", "")), {})
			nl.append(Vector4(
				float(a.get("sx", a.get("x", 0.5))), float(a.get("sy", a.get("y", 0.5))),
				float(b.get("sx", b.get("x", 0.5))), float(b.get("sy", b.get("y", 0.5)))))
			nm.append(Vector4(float(l.get("type", 0)), float(l.get("w", 0.4)),
				float(l.get("corner", 0.0)), 1.0))
		else:
			nl.append(Vector4(0.0, 0.0, 0.0, 0.0))
			nm.append(Vector4(0.0, 0.0, 0.0, 0.0))

	shader_material.set_shader_parameter("node_data", nd)
	shader_material.set_shader_parameter("node_depth", ndep)
	shader_material.set_shader_parameter("link_data", nl)
	shader_material.set_shader_parameter("link_meta", nm)
	shader_material.set_shader_parameter("node_count", nodes.size())
	shader_material.set_shader_parameter("link_count", links.size())
	_push_colors()
	growth = 0.0
	_growth_target = 1.0
	shader_material.set_shader_parameter("growth", growth)
	last_spec_stats = spec.get("stats", {})

var last_spec_stats: Dictionary = {}

## 把一份精神分析结果推到 shader。
## profile 字段：
##   nucleus 0-3 / valence -1..1 / arousal 0-1 / region [4 个 0-1] / seed
## 每次换人时 growth 从 0 重新长一次，所以看得见"长出来"。
func apply_profile(profile: Dictionary) -> void:
	if shader_material == null:
		return
	nucleus_kind = clampi(int(profile.get("nucleus", nucleus_kind)), 0, 3)
	valence = clampf(float(profile.get("valence", valence)), -1.0, 1.0)
	arousal = clampf(float(profile.get("arousal", arousal)), 0.0, 1.0)
	seed_value = float(profile.get("seed", seed_value))
	var reg: Array = profile.get("region", [0.5, 0.5, 0.5, 0.5])
	if reg.size() >= 4:
		region = Vector4(clampf(float(reg[0]), 0.0, 1.0), clampf(float(reg[1]), 0.0, 1.0),
			clampf(float(reg[2]), 0.0, 1.0), clampf(float(reg[3]), 0.0, 1.0))

	shader_material.set_shader_parameter("nucleus_kind", nucleus_kind)
	shader_material.set_shader_parameter("valence", valence)
	shader_material.set_shader_parameter("arousal", arousal)
	shader_material.set_shader_parameter("region", region)
	shader_material.set_shader_parameter("seed", seed_value)
	_push_colors()
	# 重新生长：先归零再线性推到 1
	growth = 0.0
	_growth_target = 1.0
	shader_material.set_shader_parameter("growth", growth)


## 交互标记：把"能点的地方"叠在 shader 之上。
## 位置用归一化坐标（0-1），与 shader 的构图无关，只是给人一个锚。
func set_markers(points: Array) -> void:
	_marker_points = points
	if _markers != null:
		_markers.queue_redraw()


func _draw_markers() -> void:
	if _marker_points.is_empty():
		return
	var sz := size
	for p in _marker_points:
		var d: Dictionary = p
		var pos := Vector2(float(d.get("x", 0.5)) * sz.x, float(d.get("y", 0.5)) * sz.y)
		var accent := Color("d9b983") if bool(d.get("hot", false)) else Color("a4c6a8")
		var rr := 3.0 + 0.6 * sin(_pulse * 2.2 + pos.x * 0.02)
		_markers.draw_circle(pos, rr + 2.5, Color(accent.r, accent.g, accent.b, 0.14))
		_markers.draw_arc(pos, rr + 3.5, 0.0, TAU, 16, Color(accent.r, accent.g, accent.b, 0.55), 1.0)
		_markers.draw_circle(pos, 1.6, accent)


## 供测试/调试读取当前 uniform
func uniforms() -> Dictionary:
	return {
		"nucleus": nucleus_kind, "valence": valence, "arousal": arousal,
		"region": region, "seed": seed_value, "growth": growth,
	}


func has_shader() -> bool:
	return shader_material != null and shader_material.shader != null


func _kind_id(kind: String) -> int:
	match kind:
		"core": return 0
		"hub": return 1
		"evidence": return 2
		"defense": return 3
		"relation": return 4
		_: return 5
