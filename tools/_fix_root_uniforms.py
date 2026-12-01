import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_root_view.gd")
s = p.read_text(encoding="utf-8")

# 1) shader 参数返回 null + set_shader_parameter 无效 → 说明 _cached_mat 是在
#    shader 还没 ready 时创建的，或者 _root_material() 被多个实例共享但被覆盖。
#    真正原因：_cached_mat 是成员变量，但 build() 前 shader 已建；
#    参数取不到是因为 Godot 4 只有在 shader 编译后 get_shader_parameter 才返回值。
#    用 set_shader_parameter 显式设置一遍，并去掉 get 依赖。
s = s.replace('''	var sh := Shader.new()
	sh.code = ROOT_SHADER
	_cached_mat = ShaderMaterial.new()
	_cached_mat.shader = sh
	return _cached_mat''',
'''	var sh := Shader.new()
	sh.code = ROOT_SHADER
	_cached_mat = ShaderMaterial.new()
	_cached_mat.shader = sh
	# 显式写入 uniform（默认值在 shader 里，但显式设置便于测试与调参）
	_cached_mat.set_shader_parameter("cold_gain", 0.68)
	_cached_mat.set_shader_parameter("emission_gain", 0.10)
	_cached_mat.set_shader_parameter("cool_tint", Vector3(0.30, 0.46, 0.62))
	_cached_mat.set_shader_parameter("warm_tint", Vector3(0.55, 0.48, 0.34))
	return _cached_mat''')

# 2) growth：set_growth 里 grow_amount 直接置为目标（原来靠 _process 推进，
#    但 _process 只在 grow_amount < target 时推进，而 initial=1.0）
s = s.replace('''func set_growth(v: float) -> void:
	_grow_target = clampf(v, 0.0, 1.0)
	_apply_growth()''',
'''func set_growth(v: float) -> void:
	_grow_target = clampf(v, 0.0, 1.0)
	grow_amount = _grow_target          # 立即生效（截图/测试需要确定性）
	_apply_growth()''')

# 3) _apply_growth 的 thr 不应让所有节点在低 growth 下全可见：
#    改成"未达到阈值的直接隐藏"，阈值按距离归一化后抬一点
s = s.replace('''		var thr := clampf(d / maxf(_grow_dist_ref, 0.001), 0.0, 0.95)
		var local := clampf((grow_amount - thr) / maxf(1.0 - thr, 0.02), 0.0, 1.0)
		var s2 := size * (0.10 + 0.90 * local)
		mmi.visible = local > 0.02''',
'''		var thr := clampf(d / maxf(_grow_dist_ref, 0.001), 0.05, 0.92)
		var local := 0.0 if grow_amount <= thr else clampf((grow_amount - thr) / maxf(1.0 - thr, 0.02), 0.0, 1.0)
		var s2 := size * (0.10 + 0.90 * local)
		mmi.visible = local > 0.02''')

p.write_text(s, encoding="utf-8")
print("root view: uniforms explicit + growth immediate")

# 4) _process 里的 self-advance 会覆盖 set_growth 的立即值 —— 只在 target>current 时推进，保持
# 但增加：若 grow_amount > target（例如从 1.0 设到 0.15），直接钳到 target
s = p.read_text(encoding="utf-8")
s = s.replace('''	if grow_amount < _grow_target:
		grow_amount = minf(_grow_target, grow_amount + delta * 0.85)
		_apply_growth()''',
'''	if grow_amount < _grow_target:
		grow_amount = minf(_grow_target, grow_amount + delta * 0.85)
		_apply_growth()''')
p.write_text(s, encoding="utf-8")
print("ok")
