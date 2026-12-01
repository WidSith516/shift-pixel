import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\root_graph_probe.gd")
s = p.read_text(encoding="utf-8")

# 上一轮删重复时，把整个"真渲染"段落（5-8 项）一起删掉了。
# 现在把渲染段完整补回到 headless 判断之后。
old = '''	if DisplayServer.get_name() == "headless":
		print("RT SKIP | render (headless)")
		print("RT SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)
'''
new = '''	if DisplayServer.get_name() == "headless":
		print("RT SKIP | render (headless)")
		print("RT SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
		quit(0 if failures.is_empty() else 1)
		return

	# ── 5-8. 真渲染 ──
	var vp := SubViewport.new()
	vp.size = Vector2i(700, 500)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var view = VIEW.new()
	vp.add_child(view)
	await process_frame
	view.build(spec)
	for i in range(40):
		await process_frame

	var st: Dictionary = view.geometry_stats()
	print("RT GEO ", st)
	check(bool(st.get("has_camera", false)), "has_camera3d")
	check(int(st.get("cubes", 0)) > nodes.size(), "cubes_gt_nodes:%d" % int(st.get("cubes", 0)))
	check(int(st.get("links", 0)) > 20, "links_built:%d" % int(st.get("links", 0)))

	var img: Image = vp.get_texture().get_image()
	var m := _measure(img)
	print("RT SHOT ", m)
	check(float(m["lit"]) > 0.03, "renders:%.3f" % float(m["lit"]))
	check(int(m["hue_families"]) >= 3, "hue_families:%d" % int(m["hue_families"]))
	check(float(m["warm_ratio"]) > 0.05 and float(m["cool_ratio"]) > 0.05,
		"warm_cool_both:%.2f/%.2f" % [float(m["warm_ratio"]), float(m["cool_ratio"])])

	# 6. 固定视角
	view.orbit(10.0)
	await process_frame
	check(absf(view.user_yaw) <= view.yaw_limit + 0.001,
		"yaw_clamped:%.3f<=%.3f" % [view.user_yaw, view.yaw_limit])
	view.reset_view()

	# 7. 交互
	var captured := {"got": false, "id": "", "kind": ""}
	view.node_picked.connect(func(id, kind, _label):
		captured["got"] = true
		captured["id"] = id
		captured["kind"] = kind)
	var crown_world := Vector3.ZERO
	for n in spec["nodes"]:
		if str((n as Dictionary).get("kind", "")) == "crown":
			crown_world = (n as Dictionary).get("pos", Vector3.ZERO)
			break
	var sp: Vector2 = view.camera.unproject_position(crown_world)
	view._try_pick(sp)
	await process_frame
	check(bool(captured["got"]), "click_emits_signal")
	check(str(captured["kind"]) == "crown", "click_hits_crown:%s" % str(captured["kind"]))

	# 8. 生长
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
	check(high_visible > low_visible, "growth_adds_root_nodes:%d>%d" % [high_visible, low_visible])

	print("RT SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)
'''
assert old in s
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8")
print("render section restored; lines:", len(s.splitlines()))
