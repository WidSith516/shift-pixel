extends SceneTree
## Capture genuine resident interaction states for the in-game one-page guide.
const SHELL = preload("res://game_shell.gd")
const LOCALE = preload("res://locale_service.gd")

func _initialize() -> void:
	call_deferred("run")

func wait_frames(count: int = 4) -> void:
	for i in range(count):
		await process_frame

func capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	print("PAYLOAD " + label + " " + Marshalls.raw_to_base64(root.get_texture().get_image().save_png_to_buffer()))

func run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("RESIDENT_GUIDE_CAPTURE requires a graphical renderer")
		quit(1)
		return
	root.size = Vector2i(1280, 720)
	LOCALE._session_initialized = true
	LOCALE._session_locale = "zh_CN"
	var shell = SHELL.new()
	root.add_child(shell)
	await wait_frames(15)
	if is_instance_valid(shell.modal):
		await capture("guide_page")
	shell._close_modal()
	shell.guide.restart()
	await wait_frames(4)
	shell._goto_tab("场景")
	await wait_frames(4)
	await capture("resident_scene")
	var pid := str(shell.sim.state.residents[0].id)
	shell._focus_resident_from_roster(pid)
	await wait_frames(5)
	await capture("resident_wheel")
	var wheel= shell.resident_wheel
	var assign_button:Button=wheel.buttons.assign
	wheel.begin_drag(wheel.center)
	wheel.update_drag(assign_button.position+assign_button.size*0.5)
	await wait_frames(2)
	var task_button:Button=wheel.task_buttons["water"]
	var task_point:=task_button.position+task_button.size*0.5
	wheel.update_drag(task_point)
	await wait_frames(6)
	await capture("resident_task_ring")
	wheel.end_drag(task_point)
	await wait_frames(6)
	await capture("resident_assign")
	print("RESIDENT_GUIDE_CAPTURE complete")
	quit(0)
