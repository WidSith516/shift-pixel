# Captures live UI frames of the Godot prototype via a SubViewport.
# The harness receives PNG buffers over stdout because user:// is unavailable.
extends SceneTree

const GAME = preload("res://game_shell.gd")
const GRAYBOX = preload("res://room_graph_graybox.tscn")

var _viewport: SubViewport
var _container: Node

func _initialize() -> void:
	call_deferred("_run")

func _frames(count: int = 10) -> void:
	for i in range(count):
		await process_frame
	await RenderingServer.frame_post_draw

func _capture(label: String) -> void:
	var image := _viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	print("PNG_BEGIN " + label)
	print(Marshalls.raw_to_base64(image.save_png_to_buffer()))
	print("PNG_END " + label)

func _run() -> void:
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(1600, 1000)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_viewport)
	_container = Control.new()
	_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_viewport.add_child(_container)

	# 1) live v0.3 gameplay shell
	var game = GAME.new()
	_container.add_child(game)
	await _frames(14)
	_capture("v03_scene")
	game.queue_free()
	await process_frame

	# 2) the independent room-graph graybox preview
	var graybox = GRAYBOX.instantiate()
	_container.add_child(graybox)
	await _frames(20)
	graybox.view.set_camera_preset("iso")
	await _frames(6)
	_capture("graybox_floor1")
	if "floor_toggle" in graybox and graybox.floor_toggle != null:
		graybox.floor_toggle.select(1)
		graybox._floor_changed(1)
		await _frames(10)
		_capture("graybox_floor2")
		graybox.floor_toggle.select(2)
		graybox._floor_changed(2)
		await _frames(10)
		_capture("graybox_cutaway")
		graybox.view.set_camera_preset("top")
		await _frames(10)
		_capture("graybox_privacy")
		if graybox.privacy_toggle != null:
			graybox.privacy_toggle.button_pressed = false
			graybox.view.set_privacy_overlay(false)
		await _frames(10)
		_capture("graybox_privacy_off")
		if graybox.route_toggle != null:
			graybox.route_toggle.button_pressed = false
			graybox.view.set_route_overlay(false)
		await _frames(10)
		_capture("graybox_overlays_off")
		if graybox.route_toggle != null:
			graybox.route_toggle.button_pressed = true
			graybox.view.set_route_overlay(true)
		if graybox.privacy_toggle != null:
			graybox.privacy_toggle.button_pressed = false
			graybox.view.set_privacy_overlay(false)
		await _frames(10)
		_capture("graybox_routes_only")
	graybox.queue_free()
	await process_frame
	print("PHASE2_CAPTURE_COMPLETE")
	quit(0)