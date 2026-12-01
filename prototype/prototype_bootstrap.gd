extends Control
## Entry selector.
##
## 启动模式（命令行 / URL 参数）：
##   （无参数）            入局链：标题页 → 剧本 → 捏人 → 进楼
##   --room-graph-graybox  双层 PCG 灰盒预览
##   --skip-entry         跳过入局链，直接进 v0.3 主流程（调试用）
##   --smoke-v3            自动验收（无 UI）
##
## 入局产出的 payload（剧本/名单/坐标/物资/目标/讲解员参数）交给 game_shell。

const GRAYBOX = preload("res://room_graph_graybox.tscn")
const GAMEPLAY = preload("res://game_shell.gd")
const ENTRY = preload("res://entry_flow.gd")
const LOCALE = preload("res://locale_service.gd")

func _args() -> PackedStringArray:
	var out := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		out.append(str(a))
	for a in OS.get_cmdline_args():
		out.append(str(a))
	return out

func _wants(flag: String) -> bool:
	for a in _args():
		if a.contains(flag):
			return true
	return false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _wants("locale-en") or _wants("locale-zh"):
		var code := "en" if _wants("locale-en") else "zh_CN"
		LOCALE._session_locale = code
		LOCALE._session_initialized = true
		TranslationServer.set_locale(code)
	if _wants("room-graph-graybox") or _wants("graybox"):
		add_child(GRAYBOX.instantiate())
		return
	# smoke / 自动验收：跳过入局链，直接进流程（入局链等 UI 交互，headless 下会挂住）
	if _wants("skip-entry") or _wants("smoke-v3") or _wants("smoke-graybox") or _wants("smoke-dual"):
		add_child(GAMEPLAY.new())
		return
	# 默认：完整入局链
	if _wants("demo-record"):
		var autopilot = load("res://demo_autopilot.gd").new()
		add_child(autopilot)
	var entry = ENTRY.new()
	entry.name = "EntryFlow"
	entry.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(entry)
	entry.entry_ready.connect(_on_entry_ready)
	entry.begin(0)

func _on_entry_ready(payload: Dictionary) -> void:
	var shell = GAMEPLAY.new()
	# 必须在 add_child 前注入 payload：否则 shell._ready() 会先随机创建另一局世界。
	if shell.has_method("apply_entry_payload"):
		shell.apply_entry_payload(payload)
	if str(payload.get("run_kind", "normal")) == "tutorial":
		var entry := get_node_or_null("EntryFlow")
		if entry != null:
			shell.tutorial_finish_requested.connect(entry.finish_tutorial.bind(shell))
	add_child(shell)