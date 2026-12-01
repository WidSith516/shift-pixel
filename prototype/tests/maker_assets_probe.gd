extends SceneTree
## Maker 资产接入探针：证明游戏真的在用 TapTap Maker 发行的东西，而不是"参考过"。
##
## 验证三件事：
##   1. 设计令牌表（间距/圆角/字号/字体族）能从 Maker dev-kit 抽取物里读到，并带 provenance
##   2. 内嵌字体就是 Maker 那一份（像素字体 FusionPixel / 黑体 NotoSansSC），且能渲染中文
##   3. 主题的内衬/圆角确实取自令牌，不是散落的硬编码数字

const THEME = preload("res://ui_theme.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("MA PASS | ", label)
	else:
		failures.append(label)
		printerr("MA FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	# 1. 令牌表
	check(THEME.tokens_ready(), "tokens_loaded")
	var t: Dictionary = THEME.tokens()
	check(str(t.get("schema", "")) == "shift-maker-tokens-v1", "tokens_schema:%s" % str(t.get("schema", "")))
	var prov: Dictionary = t.get("provenance", {})
	check(prov.has("tokens_md"), "provenance_tokens_md")
	check(prov.has("font_pixel"), "provenance_font_pixel")
	check(prov.has("font_cjk_black"), "provenance_font_cjk")
	var fp: Dictionary = prov.get("font_pixel", {})
	check(str(fp.get("sha256", "")).length() == 64, "provenance_has_sha256")
	check(int(fp.get("bytes", 0)) > 1000000, "font_bytes_reasonable:%d" % int(fp.get("bytes", 0)))

	# 2. 令牌数值与 Maker 原表一致（PixelForge：xs4/sm8/md12/lg16/xl24/xxl32）
	check(THEME.space("xs") == 4, "space_xs:%d" % THEME.space("xs"))
	check(THEME.space("sm") == 8, "space_sm:%d" % THEME.space("sm"))
	check(THEME.space("md") == 12, "space_md:%d" % THEME.space("md"))
	check(THEME.space("lg") == 16, "space_lg:%d" % THEME.space("lg"))
	check(THEME.space("xl") == 24, "space_xl:%d" % THEME.space("xl"))
	check(THEME.radius("lg") == 4, "radius_lg:%d" % THEME.radius("lg"))
	check(THEME.font_size("display") == 28, "font_display:%d" % THEME.font_size("display"))
	check(THEME.font_size("body") == 14, "font_body:%d" % THEME.font_size("body"))

	# 3. 字体：文件存在、能装、覆盖中文
	# 打包版与 headless 都没有 .import 资源，只能用文件是否存在来判断。
	check(FileAccess.file_exists(THEME.EMBEDDED_FONT), "embedded_font_exists")
	check(FileAccess.file_exists(THEME.EMBEDDED_FALLBACK), "fallback_font_exists")
	check(FileAccess.get_file_as_bytes(THEME.EMBEDDED_FONT).size() > 1000000, "embedded_font_bytes")
	# 内嵌字体必须真的被装上（而不是悄悄退回系统字体）
	var embedded_ok := false
	var probe_font := THEME._font_from_file(THEME.EMBEDDED_FONT)
	if probe_font != null:
		embedded_ok = probe_font.get_string_size("居民", HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x > 20.0
	check(embedded_ok, "embedded_font_parses_and_renders")
	var font := THEME.load_font()
	check(font != null, "font_loads")
	if font != null:
		var probe := "交班 之后 居民 协作 防御 档案"
		var w := font.get_string_size(probe, HORIZONTAL_ALIGNMENT_LEFT, -1, 17)
		check(w.x > 100.0, "font_renders_cjk:%.1fpx" % w.x)
		# 缺字时 glyph 宽度会退化成 0 或方框宽；用逐字宽度做粗检
		var bad := 0
		for i in range(probe.length()):
			var ch := probe.substr(i, 1)
			if ch == " ":
				continue
			var gw := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 17)
			if gw.x <= 0.0:
				bad += 1
		check(bad == 0, "no_missing_glyphs:%d" % bad)

	# 4. 主题内衬确实取自令牌（md=12, sm=8）
	var th := THEME.build()
	var sb: StyleBox = th.get_stylebox("panel", "PanelContainer")
	check(sb != null, "panel_stylebox")
	if sb is StyleBoxFlat:
		var flat: StyleBoxFlat = sb
		check(int(flat.content_margin_left) == THEME.space("md"), "panel_pad_x_from_token:%d" % int(flat.content_margin_left))
		check(int(flat.content_margin_top) == THEME.space("sm"), "panel_pad_y_from_token:%d" % int(flat.content_margin_top))
		check(int(flat.corner_radius_top_left) == THEME.radius("lg"), "panel_radius_from_token:%d" % int(flat.corner_radius_top_left))
	var btn: StyleBox = th.get_stylebox("normal", "Button")
	check(btn != null, "button_stylebox")
	if btn is StyleBoxFlat:
		check(int((btn as StyleBoxFlat).content_margin_left) == THEME.space("md"), "button_pad_from_token")

	# 5. 主界面用的是同一个主题（不是自己再造一套）
	var SHELL = preload("res://game_shell.gd")
	var sh = SHELL.new()
	root.add_child(sh)
	await process_frame
	check(sh.theme != null, "shell_has_theme")
	if sh.theme != null:
		check(sh.theme.has_stylebox("normal", "Button"), "shell_theme_is_built_theme")
		var shell_btn: StyleBox = sh.theme.get_stylebox("normal", "Button")
		if shell_btn is StyleBoxFlat:
			check(int((shell_btn as StyleBoxFlat).content_margin_left) == THEME.space("md"),
				"shell_uses_maker_spacing:%d" % int((shell_btn as StyleBoxFlat).content_margin_left))

	print("MA SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)