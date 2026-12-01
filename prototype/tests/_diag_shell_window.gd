extends SceneTree
## 定位窗口模式下主界面构建卡在哪一步。

const SHELL = preload("res://game_shell.gd")
const SIM = preload("res://sim.gd")

func _initialize() -> void:
	print("STEP 0 init")
	call_deferred("run")

func run() -> void:
	print("STEP 1 run, display=", DisplayServer.get_name())
	root.size = Vector2i(1600, 1000)
	print("STEP 2 size set")
	var sim = SIM.new()
	print("STEP 3 sim new")
	sim.new_game(20261108)
	print("STEP 4 new_game, residents=", sim.state.residents.size())
	var sh = SHELL.new()
	print("STEP 5 shell new")
	root.add_child(sh)
	print("STEP 6 shell added")
	for i in range(12):
		await process_frame
		if i % 4 == 0:
			print("  frame ", i)
	print("STEP 7 frames done")
	print("STEP 8 dock=", sh.data_dock)
	print("DONE")
	quit(0)