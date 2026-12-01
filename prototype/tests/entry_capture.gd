extends SceneTree
## 入局链截图：把标题页、捏人页、角色预览渲染成 PNG（base64 输出到 stdout）。
## 窗口模式专用；headless 下跳过（Dummy 渲染器没有视口纹理）。

const ENTRY = preload("res://entry_flow.gd")
const TITLE = preload("res://title_screen.gd")
const CREATOR = preload("res://resident_creator.gd")
const SCEN = preload("res://scenario_library.gd")

const OUT_PREFIX := "PAYLOAD "

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var headless := DisplayServer.get_name() == "headless"
	if headless:
		print("CAPTURE_UI skipped: headless")
		quit(0)
		return
	root.size = Vector2i(1280, 720)

	var scenarios: Array = SCEN.load_all()
	if scenarios.is_empty():
		print("CAPTURE_UI no_scenarios")
		quit(1)
		return

	# 1. 标题页
	var title = TITLE.new()
	title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(title)
	for i in range(10):
		await process_frame
	_emit("title", _grab())

	# 选中第一个剧本，让详情填上
	title._on_pick(scenarios[0])
	for i in range(6):
		await process_frame
	_emit("title_selected", _grab())

	# 2. 捏人页
	var creator = CREATOR.new()
	creator.setup(scenarios[0], 20261108)
	creator.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(creator)
	for i in range(8):
		await process_frame
	_emit("creator_default", _grab())

	# 2b. 直接抓预览视口本身（SubViewport 自己也要画过几帧才有内容）
	for i in range(18):
		await process_frame
	_emit("preview_viewport", _grab_viewport(creator))

	# 3. 换一个选中人
	creator._select(2)
	for i in range(4):
		await process_frame
	_emit("creator_third", _grab())

	# 4. 换外观后
	creator._reroll_avatar()
	for i in range(4):
		await process_frame
	_emit("creator_rerolled", _grab())

	print("CAPTURE_UI done")
	quit(0)

func _grab_viewport(creator) -> Image:
	# 找到 SubViewportContainer 里的 SubViewport
	for c in creator.get_children():
		var vp := _find_viewport(c)
		if vp != null:
			return vp.get_texture().get_image()
	return Image.new()

func _find_viewport(node: Node) -> SubViewport:
	if node is SubViewport:
		return node
	for c in node.get_children():
		var r := _find_viewport(c)
		if r != null:
			return r
	return null

func _grab() -> Image:
	var img := root.get_texture().get_image()
	return img

func _emit(name: String, img: Image) -> void:
	var png := img.save_png_to_buffer()
	print("CAPTURE_UI %s %d bytes" % [name, png.size()])
	print(OUT_PREFIX + name + " " + Marshalls.raw_to_base64(png))