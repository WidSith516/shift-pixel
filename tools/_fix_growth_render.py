import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\root_graph_render.gd")
s = p.read_text(encoding="utf-8")

# 生长序列改用 set_growth（之前只是多等几帧，画面完全一样）
old = '''	# 生长序列
	for i in range(5):
		var vp2 := SubViewport.new()
		vp2.size = Vector2i(W, H)
		vp2.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp2)
		var view2 = VIEW.new()
		vp2.add_child(view2)
		await process_frame
		view2.build(layout.build(_data(SCENARIOS[0]["w"])))
		# 通过缩小节点模拟生长：这里直接不同帧数即可（渲染器无 growth 参数时也能看出）
		for k in range(6 + i * 8):
			await process_frame
		_emit("growth_%d" % i, vp2.get_texture().get_image())
		root.remove_child(vp2)
		vp2.queue_free()
		await process_frame'''
new = '''	# 生长序列：用 set_growth 强制不同进度
	for i in range(5):
		var vp2 := SubViewport.new()
		vp2.size = Vector2i(W, H)
		vp2.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp2)
		var view2 = VIEW.new()
		vp2.add_child(view2)
		await process_frame
		view2.build(layout.build(_data(SCENARIOS[0]["w"])))
		view2.set_growth(float(i) / 4.0)
		for k in range(4):
			await process_frame
		_emit("growth_%d" % i, vp2.get_texture().get_image())
		root.remove_child(vp2)
		vp2.queue_free()
		await process_frame'''
assert old in s
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8")
print("growth sequence uses set_growth")

# 探针补一条生长断言
p2 = pathlib.Path(r"D:\shift-pixel\prototype\tests\root_graph_probe.gd")
s2 = p2.read_text(encoding="utf-8")
if "growth_adds_root" not in s2:
    s2 = s2.replace('''	print("RT SUMMARY | passes=%d failures=%d" % [passes, failures.size()])''',
'''	# 8. 生长：0.2 与 1.0 的可见几何量必须不同
	view.set_growth(0.2)
	for i in range(6):
		await process_frame
	var low_cubes: int = 0
	for id in view.node_nodes:
		var mm3: MultiMeshInstance3D = view.node_nodes[id]
		if mm3.visible:
			low_cubes += 1
	view.set_growth(1.0)
	for i in range(30):
		await process_frame
	var high_cubes: int = 0
	for id2 in view.node_nodes:
		var mm4: MultiMeshInstance3D = view.node_nodes[id2]
		if mm4.visible:
			high_cubes += 1
	check(high_cubes > low_cubes, "growth_adds_root_nodes:%d>%d" % [high_cubes, low_cubes])

	print("RT SUMMARY | passes=%d failures=%d" % [passes, failures.size()])''')
    p2.write_text(s2, encoding="utf-8")
    print("growth assertion added")
