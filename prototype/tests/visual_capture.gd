extends SceneTree
const SIM=preload("res://sim.gd")
const VIEW=preload("res://world_view.gd")
func _initialize() -> void:
	call_deferred("_capture")
func _capture() -> void:
	root.size=Vector2i(1600,1000)
	var sim=SIM.new()
	sim.new_game(177162)
	# Populate the capture from an executed, reproducible planning segment.
	sim.execute(sim.default_board())
	var view=VIEW.new()
	root.add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.refresh(sim.state)
	for i in range(12):
		await process_frame
	_emit_image("base",view.viewport.get_texture().get_image())
	view.focus_zone(3)
	for i in range(8):
		await process_frame
	_emit_image("archive_detail",view.viewport.get_texture().get_image())
	view.set_view_mode("materials")
	for i in range(8):
		await process_frame
	_emit_image("materials",view.viewport.get_texture().get_image())
	view.queue_free()
	await process_frame
	print("GPU_CAPTURE_COMPLETE")
	quit(0)
func _emit_image(label: String,image: Image) -> void:
	# The harness receives a PNG buffer over stdout; screenshots do not depend
	# on editor import-cache or native image-save permissions.
	print("PNG_BEGIN "+label)
	print(Marshalls.raw_to_base64(image.save_png_to_buffer()))
	print("PNG_END "+label)
