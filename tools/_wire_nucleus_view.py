import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_fractal_view.gd")
s = p.read_text(encoding="utf-8")

# 换成"从核生成"的 shader
s = s.replace('const SHADER_PATH := "res://shaders/psyche_fractal.gdshader"',
              'const SHADER_PATH := "res://shaders/psyche_nucleus.gdshader"')

# 参数：核类型 / 情感 / 唤起 / 四区激活 / 生长
old = '''var frag_level := 0.35
var occl_level := 0.15
var energy_level := 0.5
var node_level := 0.4
var seed_value := 0.0'''
new = '''var nucleus_kind := 0        # 0 记忆 / 1 防御 / 2 冲动 / 3 关系
var valence := 0.0           # -1 压抑 … +1 稳定
var arousal := 0.5           # 唤起
var region := Vector4(0.5, 0.5, 0.5, 0.5)   # 四区激活（记忆/防御/冲动/关系）
var seed_value := 0.0
var growth := 0.0            # 从 0 长到 1
var _growth_target := 1.0'''
assert old in s
s = s.replace(old, new, 1)

# apply_profile：改成核参数
old2 = s[s.index("## 把一份精神分析结果推到 shader。"):s.index("## 交互标记")]
new2 = '''## 把一份精神分析结果推到 shader。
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
	# 重新生长：先归零再线性推到 1
	growth = 0.0
	_growth_target = 1.0
	shader_material.set_shader_parameter("growth", growth)


'''
s = s.replace(old2, new2, 1)

# _process：生长推进
old3 = '''func _process(delta: float) -> void:
	# 只有标记层需要重绘；shader 自己走 TIME，不用每帧推 uniform。
	if _marker_points.is_empty():
		return
	_pulse += delta
	_markers.queue_redraw()'''
new3 = '''func _process(delta: float) -> void:
	# 生长：约 1.1 秒长满，看得见"在长"
	if shader_material != null and growth < _growth_target:
		growth = minf(_growth_target, growth + delta * 0.9)
		shader_material.set_shader_parameter("growth", growth)
	if _marker_points.is_empty():
		return
	_pulse += delta
	_markers.queue_redraw()'''
assert old3 in s
s = s.replace(old3, new3, 1)

# uniforms() 供测试
s = s.replace('''	return {
		"frag": frag_level, "occl": occl_level, "energy": energy_level,
		"nodes": node_level, "seed": seed_value,
	}''',
'''	return {
		"nucleus": nucleus_kind, "valence": valence, "arousal": arousal,
		"region": region, "seed": seed_value, "growth": growth,
	}''')

p.write_text(s, encoding="utf-8")
print("psyche view: nucleus shader + growth animation")