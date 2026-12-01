import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_fractal_view.gd")
s = p.read_text(encoding="utf-8")

s = s.replace('const SHADER_PATH := "res://shaders/psyche_nucleus.gdshader"',
              'const SHADER_PATH := "res://shaders/psyche_voxel_graph.gdshader"\n'
              'const PALETTE_PATH := "res://data/reference_palette.json"')

# 成员：四维度色 + 层叠
old = '''var nucleus_kind := 0        # 0 记忆 / 1 防御 / 2 冲动 / 3 关系'''
new = '''var dim_colors: Array = [
	Color("886843"), Color("437688"), Color("8f466b"), Color("44813f")]
var depth_mix := 0.55
var grid_cells := 26.0
var nucleus_kind := 0        # 0 记忆 / 1 防御 / 2 冲动 / 3 关系'''
assert old in s
s = s.replace(old, new, 1)

# 初始化时读 palette 并注入
old2 = '''	_markers = Control.new()'''
new2 = '''	_load_palette()
	_markers = Control.new()'''
assert old2 in s
s = s.replace(old2, new2, 1)

# 追加 _load_palette 与参数推送
old3 = '''## 把一份精神分析结果推到 shader。'''
new3 = '''## 从 reference_palette.json 读四维度色相族（参考图提取的"色彩气质"维度）。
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

## 把一份精神分析结果推到 shader。'''
assert old3 in s
s = s.replace(old3, new3, 1)

# apply_profile 里补 colors 推送
s = s.replace('''	# 重新生长：先归零再线性推到 1
	growth = 0.0''',
'''	_push_colors()
	# 重新生长：先归零再线性推到 1
	growth = 0.0''')

p.write_text(s, encoding="utf-8")
print("view: voxel graph shader + palette injection")