extends SceneTree
## 诊断：确认 shader uniform、灯光能量、growth 是否真的生效。

const LAYOUT = preload("res://psyche_root_layout.gd")
const VIEW = preload("res://psyche_root_view.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(0)
		return
	root.size = Vector2i(760, 560)
	var layout = LAYOUT.new()
	var ev: Array = []
	for i in range(9):
		ev.append({"id": "ev_%d" % i, "dim": i % 4, "weight": 0.6, "age": float(i) / 9.0})
	var spec: Dictionary = layout.build({"dimensions": [0.6, 0.5, 0.4, 0.5],
		"evidence": ev, "defenses": [{"id": "d0", "dim": 1, "intensity": 0.8}],
		"relations": [],
		"factor_weights": {"defence": 0.5, "condition": 0.18, "need": 0.14,
			"boundary": 0.1, "relation": 0.04, "institution": 0.04}})
	var vp := SubViewport.new()
	vp.size = Vector2i(760, 560)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var view = VIEW.new()
	vp.add_child(view)
	await process_frame
	view.build(spec)
	for i in range(30):
		await process_frame
	var mat: ShaderMaterial = view._root_material()
	print("DBG shader_null=", mat.shader == null)
	print("DBG cold_gain=", mat.get_shader_parameter("cold_gain"))
	print("DBG cool_tint=", mat.get_shader_parameter("cool_tint"))
	print("DBG rim_energy=", view.rim_light.light_energy)
	print("DBG grow=", view.grow_amount, " target=", view._grow_target, " ref=", view._grow_dist_ref)
	view.set_growth(0.15)
	print("DBG after_set015=", view.grow_amount)
	for i in range(10):
		await process_frame
	var low := 0
	for e in view.link_entries:
		var mmi: MultiMeshInstance3D = e["mmi"]
		if mmi.visible:
			low += mmi.multimesh.instance_count
	print("DBG low_cubes=", low, " entries=", view.link_entries.size())
	view.set_growth(1.0)
	for i in range(40):
		await process_frame
	var high := 0
	for e in view.link_entries:
		var mmi2: MultiMeshInstance3D = e["mmi"]
		if mmi2.visible:
			high += mmi2.multimesh.instance_count
	print("DBG high_cubes=", high)
	quit(0)