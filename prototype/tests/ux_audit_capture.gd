extends SceneTree
## ux_audit_capture — 主界面信息密度测量 + 出图
##
## 每个分页都统计一遍：可见控件数、其中"可点"的几个、文本总量、面板层数、
## 带数字的标签数、徽标（红点/计数）数、控件树最大深度。
## 这些数是判断"太繁杂"的唯一依据——靠感觉说不清该删哪一层。
##
## 输出：
##   UXD {json}          每页一行
##   PAYLOAD ux_<tab>    截图（由 tools/capture_all.py 解码落盘）

const SHELL = preload("res://game_shell.gd")
const SIM = preload("res://sim.gd")

var _rows: Array = []


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	if DisplayServer.get_name() == "headless":
		print("UXAUDIT skipped: headless")
		quit(0)
		return
	root.size = Vector2i(1600, 1000)
	var sim = SIM.new()
	sim.new_game(20261108)
	var sh = SHELL.new()
	root.add_child(sh)
	for i in range(14):
		await process_frame
	# 开场说明是浮层，会挡住整个主界面：测量前先关掉
	if bool(sh.intro_open) and sh.has_method("_close_modal"):
		sh._close_modal()
		for i in range(6):
			await process_frame

	var tabs: TabContainer = _find_tabs(sh)
	if tabs == null:
		print("UXAUDIT no tabs")
		quit(1)
		return
	# 布局实测：谁把宽度吃掉了，只能量不能猜
	var ui_col: Control = null
	var uc = sh.find_child("UIColumn", true, false)
	if uc is Control:
		ui_col = uc
	print("UXW root=%s middle_min=%s ui_col=%s tabs=%s tabs_min=%s dock=%s dock_min=%s drawer=%s"
		% [str(root.size), str(sh.root_column.get_combined_minimum_size()),
		str(ui_col.size) if ui_col != null else "-", str(tabs.size),
		str(tabs.get_combined_minimum_size()),
		str(sh.data_dock.size) if sh.data_dock != null else "-",
		str(sh.data_dock.get_combined_minimum_size()) if sh.data_dock != null else "-",
		str(sh.res_drawer.size) if sh.res_drawer != null else "-"])
	for i in range(tabs.get_tab_count()):
		tabs.current_tab = i
		for k in range(10):
			await process_frame
		var name := "ux_%d_%s" % [i, str(tabs.get_tab_title(i))]
		var m := _measure(sh)
		m["tab"] = str(tabs.get_tab_title(i))
		m["page"] = i
		# 裁剪检测：TabContainer 不会因为子页太大而变大，超出的部分直接被切掉。
		# 只看根布局的最小尺寸会漏掉这种「页面级溢出」，所以逐页比一次。
		var page: Node = tabs.get_child(i)
		if page is Control:
			var need: Vector2 = (page as Control).get_combined_minimum_size()
			m["need"] = [int(need.x), int(need.y)]
			m["have"] = [int(tabs.size.x), int(tabs.size.y)]
			if need.x > tabs.size.x + 1 or need.y > tabs.size.y + 1:
				m["clipped"] = true
				print("UXCLIP %s need=%s have=%s" % [str(tabs.get_tab_title(i)), str(need), str(tabs.size)])
		_rows.append(m)
		print("UXD " + JSON.stringify(m))
		var png: PackedByteArray = root.get_texture().get_image().save_png_to_buffer()
		print("PAYLOAD " + name + " " + Marshalls.raw_to_base64(png))

	# 抽屉展开态：多一层浮层之后的密度
	if sh.res_drawer != null and sh.res_drawer.has_method("toggle"):
		sh.res_drawer.toggle()
		for k in range(10):
			await process_frame
		var m2 := _measure(sh)
		m2["tab"] = "资源抽屉展开"
		_rows.append(m2)
		print("UXD " + JSON.stringify(m2))
		var png2: PackedByteArray = root.get_texture().get_image().save_png_to_buffer()
		print("PAYLOAD ux_drawer " + Marshalls.raw_to_base64(png2))

	print("UXAUDIT done pages=%d" % _rows.size())
	quit(0)


func _find_tabs(node: Node) -> TabContainer:
	if node is TabContainer:
		return node
	for c in node.get_children():
		var r := _find_tabs(c)
		if r != null:
			return r
	return null


## 只统计"玩家真的看得见"的控件：自身与所有祖先都 visible
func _measure(root_node: Node) -> Dictionary:
	var acc := {
		"controls": 0, "buttons": 0, "options": 0, "edits": 0, "lists": 0,
		"labels": 0, "rich": 0, "panels": 0, "badges": 0, "numeric": 0,
		"chars": 0, "depth": 0, "interactive": 0, "text_chars_top": 0,
	}
	_walk(root_node, 0, acc, true)
	acc["interactive"] = int(acc["buttons"]) + int(acc["options"]) + int(acc["edits"]) + int(acc["lists"])
	return acc


func _walk(node: Node, depth: int, acc: Dictionary, parent_visible: bool) -> void:
	for c in node.get_children():
		var vis := parent_visible
		if c is CanvasItem:
			vis = parent_visible and (c as CanvasItem).visible
		if not vis:
			continue
		acc["depth"] = maxi(int(acc["depth"]), depth + 1)
		if c is Control:
			acc["controls"] = int(acc["controls"]) + 1
		if c is Button:
			acc["buttons"] = int(acc["buttons"]) + 1
			var t := str((c as Button).text)
			acc["chars"] = int(acc["chars"]) + t.length()
			if _is_badge(c, t):
				acc["badges"] = int(acc["badges"]) + 1
			if _has_digit(t):
				acc["numeric"] = int(acc["numeric"]) + 1
		elif c is OptionButton:
			acc["options"] = int(acc["options"]) + 1
			acc["chars"] = int(acc["chars"]) + str((c as OptionButton).text).length()
		elif c is LineEdit:
			acc["edits"] = int(acc["edits"]) + 1
		elif c is ItemList:
			acc["lists"] = int(acc["lists"]) + 1
		elif c is Label:
			acc["labels"] = int(acc["labels"]) + 1
			var lt := str((c as Label).text)
			acc["chars"] = int(acc["chars"]) + lt.length()
			if _is_badge(c, lt):
				acc["badges"] = int(acc["badges"]) + 1
			if _has_digit(lt):
				acc["numeric"] = int(acc["numeric"]) + 1
		elif c is RichTextLabel:
			acc["rich"] = int(acc["rich"]) + 1
			var rt := str((c as RichTextLabel).text)
			acc["chars"] = int(acc["chars"]) + rt.length()
			if _has_digit(rt):
				acc["numeric"] = int(acc["numeric"]) + 1
		elif c is PanelContainer or c is Panel:
			acc["panels"] = int(acc["panels"]) + 1
		_walk(c, depth + 1, acc, vis)


func _is_badge(c: Control, text: String) -> bool:
	if text.begins_with("+") and text.substr(1).is_valid_int():
		return true
	if c is Label and (c as Label).get_theme_font_size("font_size") <= 9 and text.strip_edges() != "":
		return true
	return false


func _has_digit(s: String) -> bool:
	for ch in s:
		if ch >= "0" and ch <= "9":
			return true
	return false
