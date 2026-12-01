extends SceneTree
## shell_parse_probe — 只验证 game_shell.gd 能否解析 + 关键骨架字段/方法是否存在。
## 不实例化场景、不需要显示，所以能跑在 --headless 里，快速挡住语法错误。

const SHELL = preload("res://game_shell.gd")

var _pass := 0
var _fail := 0


func _initialize() -> void:
	var inst = SHELL.new()
	var props: Array = []
	for d in inst.get_property_list():
		props.append(str(d.get("name", "")))
	for n in ["presence_rail", "presence_expanded", "todo_badge", "tier_label",
			"follow_label", "bar_crit", "bar_warn", "bar_ok", "tempo_label", "more_button"]:
		if n in props:
			_pass += 1
		else:
			_fail += 1
			print("SHELLPARSE FAIL missing field %s" % n)
	var methods: Array = []
	for d in inst.get_method_list():
		methods.append(str(d.get("name", "")))
	for f in ["_nav_button", "_on_more_pressed", "_build_presence_rail", "_lock_follow",
			"_observe_now", "_move_to_selected", "_refresh_console", "_name_of"]:
		if f in methods:
			_pass += 1
		else:
			_fail += 1
			print("SHELLPARSE FAIL missing method %s" % f)
	inst.free()
	print("SHELLPARSE SUMMARY | passes=%d failures=%d" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)
