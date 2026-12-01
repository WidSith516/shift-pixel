extends SceneTree
## 主界面分页验证：三区是否真的分页、切换是否生效。
const SHELL = preload("res://game_shell.gd")
const SIM = preload("res://sim.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("TAB PASS | ", label)
	else:
		failures.append(label)
		printerr("TAB FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var sim = SIM.new()
	sim.new_game(20261108)
	var shell = SHELL.new()
	root.add_child(shell)
	await process_frame
	shell.sim = sim
	await process_frame

	# 找 TabContainer
	var tabs: TabContainer = _find_tabs(shell)
	check(tabs != null, "tab_container_exists")
	if tabs == null:
		print("TAB SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
		quit(1)
		return

	# 至少 2 页（场景 + 人物）
	check(tabs.get_tab_count() >= 2, "tab_count:%d>=2" % tabs.get_tab_count())
	var titles: Array = []
	for i in range(tabs.get_tab_count()):
		titles.append(tabs.get_tab_title(i))
	check(titles.has("场景"), "has_scene_tab:%s" % str(titles))
	check(titles.has("人物") or titles.has("OBSERVE / 人物与行动"), "has_person_tab:%s" % str(titles))

	# 切换真的生效
	tabs.current_tab = 0
	await process_frame
	var t0 := tabs.current_tab
	tabs.current_tab = 1
	await process_frame
	var t1 := tabs.current_tab
	check(t0 == 0 and t1 == 1, "tab_switches:%d->%d" % [t0, t1])

	# 一屏只显示一个子节点
	var visible_children := 0
	for c in tabs.get_children():
		if c is Control and (c as Control).visible:
			visible_children += 1
	check(visible_children == 1, "only_one_visible:%d" % visible_children)

	print("TAB SUMMARY | passes=%d failures=%d tabs=%s" % [passes, failures.size(), str(titles)])
	quit(0 if failures.is_empty() else 1)

func _find_tabs(node: Node) -> TabContainer:
	if node is TabContainer:
		return node
	for c in node.get_children():
		var r := _find_tabs(c)
		if r != null:
			return r
	return null