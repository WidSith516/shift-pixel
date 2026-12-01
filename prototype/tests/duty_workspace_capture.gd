extends SceneTree
const SHELL = preload("res://game_shell.gd")
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	root.size = Vector2i(1280, 720)
	var shell = SHELL.new()
	root.add_child(shell)
	for i in range(20):
		await process_frame
	shell._close_modal()
	shell.guide.skip()
	shell._goto_tab("场景")
	for i in range(20):
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var result := image.save_png("res://.godot/duty_workspace_review.png")
	print("DUTY_CAPTURE result=", result, " size=", image.get_size(), " world=", shell.world.size)
	shell._show_resident_inspector()
	for i in range(10):
		await process_frame
	await RenderingServer.frame_post_draw
	var inspector_result := root.get_texture().get_image().save_png("res://.godot/duty_inspector_review.png")
	print("INSPECTOR_CAPTURE result=", inspector_result)
	if is_instance_valid(shell.experience_frame):
		shell._close_experience_side()
	else:
		shell._close_top_tool_window()
	shell.locale.settings_path = "res://.godot/capture_locale.cfg"
	shell.locale.set_locale("en")
	for i in range(5):
		await process_frame
	await RenderingServer.frame_post_draw
	var english_small_result := root.get_texture().get_image().save_png("res://.godot/duty_english_small_review.png")
	root.size = Vector2i(1920, 1080)
	for i in range(20):
		await process_frame
	await RenderingServer.frame_post_draw
	var english_result := root.get_texture().get_image().save_png("res://.godot/duty_english_review.png")
	print("ENGLISH_CAPTURE result=", english_result, " size=", root.get_texture().get_image().get_size())
	quit(0 if result == OK and inspector_result == OK and english_small_result == OK and english_result == OK else 1)
