extends SceneTree

const MENU = preload("res://main_menu.gd")
const ENTRY = preload("res://entry_flow.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("MENU PASS | ", label)
	else:
		failures.append(label)
		printerr("MENU FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var entry = ENTRY.new()
	entry.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(entry)
	entry.begin(20261130)
	await process_frame

	check(entry.main_menu != null and entry.main_menu.visible, "first_screen_is_main_menu")
	print("BOOT_ARGS=", OS.get_cmdline_user_args(), " MENU_LOCALE=", entry.main_menu.locale.locale)
	var is_english: bool = str(entry.main_menu.locale.locale) == "en"
	check(_find_text(entry.main_menu, "EXHAUSTION LINE") if is_english else _find_text(entry.main_menu, "耗竭线"), "brand_text_matches_locale")
	check(_find_text(entry.main_menu, "SHIFT SIMULATION") if is_english else _find_text(entry.main_menu, "交班模拟"), "subtitle_matches_locale")
	check(_find_named(entry.main_menu, "StartNew") != null, "new_shift_button_exists")
	check(entry.main_menu.continue_button.disabled == not entry.main_menu.has_saved_run(), "continue_matches_saved_run")
	var backdrop = _find_named(entry.main_menu, "TripoBackdrop")
	check(backdrop is TextureRect and (backdrop as TextureRect).texture != null, "tripo_background_loaded")

	entry.main_menu._show_about()
	await process_frame
	var notes = _find_named(entry.main_menu, "ContentNotesModal")
	check(notes != null, "content_notes_open")
	var notes_text := _find_text(entry.main_menu, "does not include local model") if is_english else _find_text(entry.main_menu, "不执行本地 AI 推理")
	check(notes_text, "web_ai_boundary_disclosed")
	entry.main_menu._about_layer.queue_free()
	entry.main_menu._about_layer = null

	entry._on_start_new_requested()
	await process_frame
	check(entry.title_screen != null and entry.title_screen.visible, "start_new_opens_scenario_picker")
	print("TITLE_LOCALE=", entry.title_screen.locale.locale, " TABLE_SIZE=", entry.title_screen.locale.table.size(), " TITLE_LOOKUP=", entry.title_screen.locale.lookup("entry.title"))
	if entry.title_screen._cards.get_child_count() > 0:
		print("FIRST_SCENARIO_BUTTON=", (entry.title_screen._cards.get_child(0) as Button).text)
	entry._on_back_to_main_menu()
	await process_frame
	check(entry.main_menu.visible and not entry.title_screen.visible, "scenario_picker_returns_to_menu")

	print("MENU SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)

func _find_named(node: Node, target: String) -> Node:
	if node.name == target:
		return node
	for child in node.get_children():
		var found := _find_named(child, target)
		if found != null:
			return found
	return null

func _find_text(node: Node, target: String) -> bool:
	if node is Label and str((node as Label).text).contains(target):
		return true
	for child in node.get_children():
		if _find_text(child, target):
			return true
	return false
