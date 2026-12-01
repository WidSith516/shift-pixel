extends SceneTree
## Short automatic walk-through recorded through Godot's --write-movie option.
const SHELL = preload("res://game_shell.gd")
const LOCALE = preload("res://locale_service.gd")

func _initialize() -> void:
	call_deferred("run")

func frames(count: int) -> void:
	for i in range(count):
		await process_frame

func run() -> void:
	root.size = Vector2i(1280, 720)
	LOCALE._session_initialized = true
	LOCALE._session_locale = "zh_CN"
	var shell = SHELL.new()
	root.add_child(shell)
	await frames(25)
	if is_instance_valid(shell.modal):shell._close_modal()
	shell.guide.restart()
	await frames(30)
	var pid := str(shell.sim.state.residents[0].id)
	shell._focus_resident_from_roster(pid)
	await frames(60)
	var wheel= shell.resident_wheel
	var assign_button:Button=wheel.buttons.assign
	wheel.begin_drag(wheel.center)
	wheel.update_drag(assign_button.position+assign_button.size*0.5)
	await frames(45)
	var task_button:Button=wheel.task_buttons["water"]
	var task_point:=task_button.position+task_button.size*0.5
	wheel.update_drag(task_point)
	await frames(45)
	wheel.end_drag(task_point)
	await frames(60)
	print("RESIDENT_GUIDE_MOVIE complete")
	quit(0)
