extends SceneTree
## 主界面分页渲染验证：三页切换后各页都有内容。
const SHELL = preload("res://game_shell.gd")
const SIM = preload("res://sim.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		print("UIRENDER skipped: headless")
		quit(0)
		return
	root.size = Vector2i(1600, 1000)
	var sim = SIM.new()
	sim.new_game(20261108)
	var sh = SHELL.new()
	root.add_child(sh)
	for i in range(12):
		await process_frame
	sh.sim = sim
	await process_frame

	var tabs: TabContainer = _find(sh)
	if tabs == null:
		print("UIRENDER no tabs")
		quit(1)
		return
	print("UIRENDER tabs=", tabs.get_tab_count())
	for i in range(tabs.get_tab_count()):
		tabs.current_tab = i
		for k in range(8):
			await process_frame
		var img: Image = root.get_texture().get_image()
		var png := img.save_png_to_buffer()
		var name := "tab_%d_%s" % [i, str(tabs.get_tab_title(i))]
		print("UIRENDER %s %d" % [name, png.size()])
		print("PAYLOAD " + name + " " + Marshalls.raw_to_base64(png))
	print("UIRENDER done")
	quit(0)

func _find(node: Node) -> TabContainer:
	if node is TabContainer:
		return node
	for c in node.get_children():
		var r := _find(c)
		if r != null:
			return r
	return null