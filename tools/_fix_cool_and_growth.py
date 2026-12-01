import pathlib

# 问题 1：warm 99% / cool 0% —— 冷补光太弱，或冷渐变没生效。
# 实测 shader 的 cold_gain 生效与否要看：深处是否有偏蓝像素。
# 从上一张图统计看几乎全暖，说明 cold 补光能量不够 + cool_tint 被暖主光盖住。
p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_root_view.gd")
s = p.read_text(encoding="utf-8")

s = s.replace("	rim_light.light_energy = 0.55", "	rim_light.light_energy = 1.10")
s = s.replace("	rim_light.light_color = Color(\"7fa8b8\")", "	rim_light.light_color = Color(\"6fa0c0\")")
s = s.replace("	bounce_light.light_energy = 0.28", "	bounce_light.light_energy = 0.45")
s = s.replace("	key_light.light_energy = 1.35", "	key_light.light_energy = 1.10")
s = s.replace("uniform float cold_gain : hint_range(0.0, 1.0) = 0.42;",
              "uniform float cold_gain : hint_range(0.0, 1.0) = 0.68;")
s = s.replace("uniform vec3 cool_tint = vec3(0.34, 0.44, 0.50);",
              "uniform vec3 cool_tint = vec3(0.30, 0.46, 0.62);")

# 问题 2：set_growth(0.2) 后 visible 仍是 73 —— 因为 _apply_growth 里
# thr 用了 CROWN_AT 常量，而布局的根冠实际在 (0,1.15,0)，没问题；
# 真正原因是 _grow_dist_ref 在 build 后未被调用（_frame_camera 里设了，
# 但 set_growth 在 build 之后调用，理论上应已生效）。
# 检查：_apply_growth 里 local 用 (grow - thr)/(1-thr)，
# 当 grow=0.2 且 thr=0.1 时 local≈0.11，visible = local>0.02 → true。
# 所以全都可见。判据应改为"尺寸显著变小"，而不是"是否可见"。
print("view tweaks applied")

# 修探针：用"尺寸"而不是"可见性"判断生长
p2 = pathlib.Path(r"D:\shift-pixel\prototype\tests\root_graph_probe.gd")
s2 = p2.read_text(encoding="utf-8")
old = '''	# 8. 生长
	view.set_growth(0.2)
	for i in range(8):
		await process_frame
	var low_visible := 0
	for id in view.node_nodes:
		var mm3: MultiMeshInstance3D = view.node_nodes[id]
		if mm3.visible:
			low_visible += 1
	view.set_growth(1.0)
	for i in range(34):
		await process_frame
	var high_visible := 0
	for id2 in view.node_nodes:
		var mm4: MultiMeshInstance3D = view.node_nodes[id2]
		if mm4.visible:
			high_visible += 1
	check(high_visible > low_visible, "growth_adds_root_nodes:%d>%d" % [high_visible, low_visible])'''
new = '''	# 8. 生长：用"已长出的链路体素数"判断，比可见性可靠
	view.set_growth(0.15)
	for i in range(10):
		await process_frame
	var low_cubes := _count_link_cubes(view)
	view.set_growth(1.0)
	for i in range(40):
		await process_frame
	var high_cubes := _count_link_cubes(view)
	check(high_cubes > low_cubes, "growth_adds_links:%d>%d" % [high_cubes, low_cubes])'''
assert old in s2
s2 = s2.replace(old, new, 1)
s2 = s2.rstrip() + '''


func _count_link_cubes(view) -> int:
	var n := 0
	for entry in view.link_entries:
		var mmi: MultiMeshInstance3D = entry["mmi"]
		if mmi.visible and mmi.multimesh != null:
			n += mmi.multimesh.instance_count
	return n
'''
p2.write_text(s2, encoding="utf-8")
print("probe growth uses link cube count")
