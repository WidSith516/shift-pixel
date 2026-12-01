extends SceneTree
## mixed_path_probe — 证明"反斜杠+正斜杠"混合路径在 FileAccess 里判为不存在
var passes := 0
var failures: Array = []
func check(ok: bool, label: String) -> void:
	if ok: passes += 1; print("MP PASS | ", label)
	else: failures.append(label); printerr("MP FAIL | ", label)
func _initialize() -> void:
	var real := ProjectSettings.globalize_path("res://icon_data.gd")
	check(FileAccess.file_exists(real), "plain_absolute_exists")
	var mixed := real.get_base_dir() + "/icon_data.gd"
	check(FileAccess.file_exists(mixed), "mixed_separator_exists")
	var bs := real.get_base_dir().replace("/", "\\") + "/icon_data.gd"
	print("MP INFO | mixed=", mixed)
	print("MP INFO | backslash_dir_plus_slash=", bs, " -> ", FileAccess.file_exists(bs))
	var norm := bs.replace("\\", "/")
	check(FileAccess.file_exists(norm), "normalised_exists")
	print("MP SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)
