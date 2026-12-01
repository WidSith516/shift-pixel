extends SceneTree
## 量一下主界面各区域实际尺寸，判断"场景是不是主区域"。

const SHELL = preload("res://game_shell.gd")
const SIM = preload("res://sim.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = Vector2i(1600, 1000)
	var sim = SIM.new()
	sim.new_game(20261108)
	var sh = SHELL.new()
	root.add_child(sh)
	for i in range(8):
		await process_frame
	sh._refresh_all()
	for i in range(4):
		await process_frame
	var app: Vector2 = sh.size
	var w: Vector2 = sh.world.size
	print("APP  %.1f x %.1f" % [app.x, app.y])
	print("WORLD %.1f x %.1f  -> x %.0f%%  y %.0f%%" % [w.x, w.y, w.x / app.x * 100.0, w.y / app.y * 100.0])
	print("NEED x>%.0f y>%.0f" % [app.x * 0.55, app.y * 0.4])
	if sh.guide_bar != null:
		print("GUIDE_BAR h=%.0f" % sh.guide_bar.size.y)
	quit(0)