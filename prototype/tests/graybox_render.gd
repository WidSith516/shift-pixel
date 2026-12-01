extends SceneTree
## 灰盒渲染探针：直出 PNG，用于验证体素家具是否真的出现在房间里。
const GEN = preload("res://room_graph_generator.gd")
const VIEW = preload("res://graybox_3d_view.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		print("GBRENDER skipped: headless")
		quit(0)
		return
	root.size = Vector2i(1500, 950)
	var manifest: Dictionary = GEN.new().generate_versioned(20261108)

	var vp := SubViewport.new()
	vp.size = Vector2i(1500, 950)
	vp.own_world_3d = true
	vp.transparent_bg = false
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)

	var view = VIEW.new()
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vp.add_child(view)
	await process_frame
	view.draw_graph(manifest)
	view.set_floor(1, true)
	view.set_route_overlay(false)
	view.set_privacy_overlay(true)
	for i in range(12):
		await process_frame
	await RenderingServer.frame_post_draw
	_emit("graybox_voxel_floor1", vp.get_texture().get_image())

	view.set_floor(2, true)
	for i in range(8):
		await process_frame
	await RenderingServer.frame_post_draw
	_emit("graybox_voxel_floor2", vp.get_texture().get_image())

	# 双层剖切
	view.set_floor(2, false)
	for i in range(8):
		await process_frame
	await RenderingServer.frame_post_draw
	_emit("graybox_voxel_cutaway", vp.get_texture().get_image())

	print("GBRENDER done")
	quit(0)

func _emit(name: String, img: Image) -> void:
	var png := img.save_png_to_buffer()
	print("GB_PNG %s %d" % [name, png.size()])
	print("PAYLOAD " + name + " " + Marshalls.raw_to_base64(png))