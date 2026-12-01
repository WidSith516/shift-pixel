extends SceneTree
const MAIN=preload("res://main.gd")
func _initialize() -> void:
	call_deferred("_run")
func _frames(count:int=8) -> void:
	for i in range(count):await process_frame
	await process_frame
func _capture(label:String) -> void:
	print("PNG_BEGIN "+label)
	print(Marshalls.raw_to_base64(root.get_texture().get_image().save_png_to_buffer()))
	print("PNG_END "+label)
func _run() -> void:
	root.size=Vector2i(1600,1000)
	var main=MAIN.new()
	root.add_child(main)
	await _frames()
	main.intro_panel.visible=false
	await _frames()
	_capture("game_ui")
	main._execute_plan()
	await _frames()
	_capture("game_report")
	main._open_asset_gallery()
	await _frames()
	_capture("reference_ui")
	main.queue_free()
	await process_frame
	print("UI_CAPTURE_COMPLETE")
	quit(0)
