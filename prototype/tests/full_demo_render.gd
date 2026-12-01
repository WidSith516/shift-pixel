extends SceneTree
## 全功能渲染验证：三页 Tab + 三个新面板 + 反馈层。
const SHELL = preload("res://game_shell.gd")
const SIM = preload("res://sim.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		print("DEMO skipped: headless")
		quit(0)
		return
	root.size = Vector2i(1600, 1000)
	# 注意：不要替换 sh.sim——shell._ready 里 ecology.setup(sim) 绑定的是它自己的 sim，
	# 换掉会造成"脑裂"：ecology 跑旧 sim、UI 读新 sim，段落永远停在 planning。
	var sh = SHELL.new()
	root.add_child(sh)
	for i in range(12):
		await process_frame
	await process_frame

	# PCG 自由生长建筑 + 新角色素体：整窗截图（全景带屋顶）
	sh._close_modal()
	sh.world.set_preview_floor(0)
	for k in range(30):
		await process_frame
	_emit("world_pcg", root.get_texture().get_image())
	# 分层预览：只渲染二层，屋顶隐藏
	sh.world.set_preview_floor(2)
	sh.world.focus_zone(0)
	for k in range(20):
		await process_frame
	_emit("world_pcg_upstairs", root.get_texture().get_image())
	sh.world.set_preview_floor(1)
	sh.world.focus_zone(-1)
	for k in range(10):
		await process_frame

	# 三页
	var tabs: TabContainer = _find(sh)
	for i in range(tabs.get_tab_count()):
		tabs.current_tab = i
		for k in range(5):
			await process_frame
		_emit("page_%d_%s" % [i, str(tabs.get_tab_title(i))], root.get_texture().get_image())

	# 采集面板
	sh._show_collection()
	for k in range(12):
		await process_frame
	_emit("panel_collection", root.get_texture().get_image())
	sh._close_modal()
	await process_frame

	# 库存面板
	sh._show_inventory()
	for k in range(10):
		await process_frame
	_emit("panel_inventory", root.get_texture().get_image())
	sh._close_modal()
	await process_frame

	# 外部面板
	sh._show_external()
	for k in range(14):
		await process_frame
	_emit("panel_external", root.get_texture().get_image())
	sh._close_modal()
	await process_frame

	# 反馈层
	if sh.feedback != null:
		sh.feedback.play_shortage("food", 3)
		for k in range(6):
			await process_frame
		_emit("feedback_shortage", root.get_texture().get_image())

	# 精神分析侧边栏：先跑两段真实段落（决策/事件/防御都真的动过），再开侧栏观察
	for seg in range(2):
		sh.ecology.paused = false
		print("DEMO_PRE %d phase=%s running=%s vb=%s" % [
			seg, str(sh.sim.state.get("phase", "")), str(sh.ecology.running),
			str(sh.sim.validate_board(sh.board))])
		sh._begin_segment()
		sh.ecology.paused = false
		var t0 := Time.get_ticks_msec()
		while str(sh.sim.state.get("phase", "")) != "review" and Time.get_ticks_msec() - t0 < 90000:
			await process_frame
		print("DEMO_SEG %d phase=%s paused=%s elapsed=%.1f running=%s notice=%s" % [
			seg, str(sh.sim.state.get("phase", "")), str(sh.ecology.paused),
			float(sh.ecology.elapsed), str(sh.ecology.running), str(sh.notice.text)])
		sh.ecology.paused = false
		for k in range(20):
			await process_frame
		sh._next_segment()
		print("DEMO_POST %d phase=%s running=%s notice=%s" % [
			seg, str(sh.sim.state.get("phase", "")), str(sh.ecology.running),
			str(sh.notice.text)])
		for k in range(6):
			await process_frame
	sh.main_tabs.current_tab = 0
	for k in range(8):
		await process_frame
	sh._show_psyche()
	var psyche_panel = _find_psyche(sh)
	for k in range(24):
		await process_frame
	print("DEMO_LAYOUT tabs=%s frame=%s dock_vis=%s phase=%s win=%s" % [
		sh.main_tabs.size, sh.psyche_frame.size, sh.data_dock.visible,
		str(sh.sim.state.get("phase", "")), root.size])
	if psyche_panel != null:
		# 观察本段防御最活跃的人：图谱对着"真的被事情抓住"的角色
		var best_i := 0
		var best_n := -1
		for i in range(psyche_panel.residents.size()):
			var st: Dictionary = (psyche_panel.residents[i] as Dictionary).get("defense_state", {})
			var n := (st.get("active", {}) as Dictionary).size()
			if n > best_n:
				best_n = n
				best_i = i
		psyche_panel._select(best_i)
		for k in range(24):
			await process_frame
	_emit("panel_psyche_sidebar", root.get_texture().get_image())
	if psyche_panel != null:
		psyche_panel._ask("recent")
		psyche_panel._analyze()
		psyche_panel._ask("relation")
		psyche_panel._analyze()
		psyche_panel._ask("recent")
		psyche_panel._analyze()
		for k in range(30):
			await process_frame
	_emit("panel_psyche_dialog", root.get_texture().get_image())
	if psyche_panel != null:
		# 滚到侧栏底部：末端心理状态提点 + 观察 + 对话全览
		var sc: Node = psyche_panel.get_parent()
		if sc is ScrollContainer:
			(sc as ScrollContainer).scroll_vertical = 4000
			for k in range(24):
				await process_frame
			_emit("panel_psyche_mood", root.get_texture().get_image())
	sh._close_psyche_side()
	await process_frame

	# 协作面板
	sh._show_cooperation()
	for k in range(14):
		await process_frame
	_emit("panel_cooperation", root.get_texture().get_image())
	sh._close_modal()
	await process_frame

	# 排班预览
	sh._show_schedule_preview()
	for k in range(10):
		await process_frame
	_emit("panel_schedule", root.get_texture().get_image())

	print("DEMO done")
	quit(0)

func _find(node: Node) -> TabContainer:
	if node is TabContainer:
		return node
	for c in node.get_children():
		var r := _find(c)
		if r != null:
			return r
	return null

func _find_psyche(node: Node) -> Control:
	if node.get_script() == preload("res://psyche_panel.gd"):
		return node as Control
	for c in node.get_children():
		var r := _find_psyche(c)
		if r != null:
			return r
	return null

func _emit(name: String, img: Image) -> void:
	var png := img.save_png_to_buffer()
	print("DEMO_PNG %s %d" % [name, png.size()])
	print("PAYLOAD " + name + " " + Marshalls.raw_to_base64(png))