extends SceneTree
const LOCALE = preload("res://locale_service.gd")
const THEME = preload("res://ui_theme.gd")
const TITLE = preload("res://title_screen.gd")
const SCEN = preload("res://scenario_library.gd")
var failures: Array = []
func check(value: bool, label: String) -> void:
	print(("PASS " if value else "FAIL ") + label)
	if not value:
		failures.append(label)
func _initialize() -> void:
	var settings := "res://.godot/locale_probe.cfg"
	var service = LOCALE.new(settings)
	check(service.table.size() > 50, "CSV table loaded")
	service.set_locale("en")
	check(service.lookup("ui.card.resource_hint").contains("estimated runway"), "quoted English CSV")
	check(service.table.get("entry.title", {}).get("zh_CN", "") == "耗竭线 / EXHAUSTION LINE", "formal Chinese masthead preserved")
	check(service.lookup("entry.title") == "EXHAUSTION LINE", "formal title uses confirmed English masthead")
	check(service.lookup("entry.title.hint").contains("closed facility"), "title identifies the game type")
	check(service.lookup("ui.settings.language_switch").contains("English") or service.lookup("entry.title") == "EXHAUSTION LINE", "english_translation_available")
	var saved_title_row: Dictionary = service.table.get("entry.title", {}).duplicate(true)
	service.table.erase("entry.title")
	check(service.lookup("entry.title") == "EXHAUSTION LINE", "imported_translation_fallback_hides_key")
	service.table["entry.title"] = saved_title_row
	check(service.lookup("entry.narrator.steady.label") == "Calm Record", "narrator role label localized")
	check(service.lookup("entry.briefing.presence").contains("residents remain inside"), "briefing English copy loads intact")
	check(service.lookup("entry.briefing.supply_line").contains("Water"), "briefing supplies are localized")
	check(service.lookup("scenario.intake_standard.objective.keep_alive.label") == "Hand over a living shift", "scenario objective is localized")
	check(TranslationServer.translate("ui.nav.value_desk") == "Duty Desk", "Godot TranslationServer registered")
	check(service.lookup("ui.record.model_note").contains("verify"), "quoted report CSV")
	check(service.last_save_error == OK, "locale setting saved")
	var reloaded = LOCALE.new(settings)
	check(reloaded.locale == "en", "locale setting restored")
	THEME.set_locale_code("en")
	var font: Font = THEME.load_font()
	check(font != null and font.has_char(0x0041) and font.has_char(0x4e2d), "unified font covers Latin and Chinese")
	var cfg: Dictionary = THEME.font_config()
	var profile: Dictionary = cfg.get("profiles", {}).get(cfg.get("default_profile", ""), {})
	check(str(profile.get("en", {}).get("primary", "")) == str(profile.get("zh_CN", {}).get("primary", "")), "same font configured")
	var previous_session := LOCALE._session_locale
	var previous_initialized := LOCALE._session_initialized
	LOCALE._session_initialized = true
	LOCALE._session_locale = "en"
	var another = LOCALE.new()
	check(another.locale == "en" and another.lookup("inventory.title") == "Inventory", "new panel inherits session language")
	LOCALE._session_locale = previous_session
	LOCALE._session_initialized = previous_initialized
	var title=TITLE.new()
	root.add_child(title)
	await process_frame
	var selected:Array=SCEN.load_all()
	if not selected.is_empty():
		title._on_pick(selected[0])
		title.locale.set_locale("en")
		await process_frame
		check(str(title._enter_button.text)=="Take the Shift →", "title_switches_language")
	print("LOCALE SUMMARY | failures=", failures)
	quit(0 if failures.is_empty() else 1)
