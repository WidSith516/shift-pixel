extends RefCounted
## Runtime localization service.
## CSV columns: key, zh_CN, en. UI code references keys, never language literals.

const TABLE_PATH := "res://data/localization/ui.csv"
const DEFAULT_LOCALE := "zh_CN"
const SUPPORTED := ["zh_CN", "en"]
const SETTINGS_PATH := "user://ui_settings.cfg"

var locale := DEFAULT_LOCALE
var table: Dictionary = {}
var settings_path := SETTINGS_PATH
var last_save_error := OK
static var _translations_registered := false
static var _native_translations_registered := false
static var _session_locale := DEFAULT_LOCALE
static var _session_initialized := false
signal changed

func _init(path: String = SETTINGS_PATH) -> void:
	settings_path = path
	load_table()
	if path == SETTINGS_PATH and _session_initialized:
		locale = _session_locale
		TranslationServer.set_locale(locale)
		return
	var config := ConfigFile.new()
	var load_error := config.load(settings_path)
	if load_error != OK and settings_path == SETTINGS_PATH:
		load_error = config.load(_portable_settings_path())
	if load_error == OK:
		var saved := str(config.get_value("ui", "locale", DEFAULT_LOCALE))
		if SUPPORTED.has(saved):
			locale = saved
	if path == SETTINGS_PATH:
		_session_locale = locale
		_session_initialized = true
	TranslationServer.set_locale(locale)

func _portable_settings_path() -> String:
	return OS.get_executable_path().get_base_dir().path_join("shift-data").path_join("ui_settings.cfg")

func load_table() -> void:
	table.clear()
	if not _translations_registered:
		var imported_count := 0
		for code in SUPPORTED:
			var translation_path: String = "res://data/localization/ui." + code + ".translation"
			var imported := ResourceLoader.load(translation_path) as Translation
			if imported != null:
				TranslationServer.add_translation(imported)
				imported_count += 1
		_native_translations_registered = imported_count > 0
		_translations_registered = _native_translations_registered
	if not FileAccess.file_exists(TABLE_PATH):
		_translations_registered = _native_translations_registered
		return
	var file := FileAccess.open(TABLE_PATH, FileAccess.READ)
	if file == null:
		return
	var header: PackedStringArray = file.get_csv_line()
	if header.is_empty():
		return
	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		if row.size() < 2 or str(row[0]).strip_edges().is_empty():
			continue
		var key := str(row[0]).strip_edges()
		var values: Dictionary = {}
		for i in range(1, row.size()):
			if i < header.size():
				values[str(header[i]).strip_edges()] = str(row[i])
		table[key] = values
	if not _translations_registered and not table.is_empty():
		for code in SUPPORTED:
			var translation := Translation.new()
			translation.locale = code
			for message_key in table:
				var translated := str((table[message_key] as Dictionary).get(code, ""))
				if not translated.is_empty():
					translation.add_message(str(message_key), translated)
			TranslationServer.add_translation(translation)
		_translations_registered = true

func lookup(key: String, fallback: String = "") -> String:
	var row: Dictionary = table.get(key, {})
	var active_locale := _session_locale if settings_path == SETTINGS_PATH and _session_initialized else locale
	var value := str(row.get(active_locale, ""))
	if value.is_empty():
		var imported_value := TranslationServer.translate(key)
		if imported_value != key:
			value = imported_value
	if value.is_empty():
		value = str(row.get(DEFAULT_LOCALE, ""))
	if value.is_empty():
		value = fallback if not fallback.is_empty() else key
	return value

func set_locale(next_locale: String) -> void:
	var active_locale := _session_locale if settings_path == SETTINGS_PATH and _session_initialized else locale
	if not SUPPORTED.has(next_locale) or next_locale == active_locale:
		return
	locale = next_locale
	if settings_path == SETTINGS_PATH:
		_session_locale = locale
		_session_initialized = true
	TranslationServer.set_locale(locale)
	var config := ConfigFile.new()
	config.load(settings_path)
	config.set_value("ui", "locale", locale)
	last_save_error = config.save(settings_path)
	if last_save_error != OK and settings_path == SETTINGS_PATH:
		var portable := _portable_settings_path()
		var dir_error := DirAccess.make_dir_recursive_absolute(portable.get_base_dir())
		if dir_error == OK:
			last_save_error = config.save(portable)
		else:
			last_save_error = dir_error
	changed.emit()

func toggle_locale() -> void:
	var active_locale := _session_locale if settings_path == SETTINGS_PATH and _session_initialized else locale
	set_locale("en" if active_locale == "zh_CN" else "zh_CN")

func locale_label() -> String:
	var active_locale := _session_locale if settings_path == SETTINGS_PATH and _session_initialized else locale
	return "English" if active_locale == "en" else "简体中文"
