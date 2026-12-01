extends RefCounted
## 共享主题：统一 CJK 字体、字号、行距与配色。
##
## 起这个文件的原因：game_shell 自己建了主题，但 title_screen / resident_creator /
## entry_flow 是新建的，没继承任何主题，于是用了 Godot 默认字体——默认字体不含中文，
## 界面上就是一片方块。所有新界面必须调 apply()。
##
## 2026-11-10 起：间距 / 圆角 / 字号 / 字体族改为读 Maker dev-kit 抽出的令牌表
## （prototype/data/maker_tokens.json，由 tools/extract_maker_tokens.py 生成，
##  带源文件 SHA256 可复核）。这样布局尺度不是拍脑袋写的数字。

## 字体候选：按优先级找第一个装了的。Windows 上雅黑一定在，Web 版靠打包内嵌。
const FONT_CANDIDATES := [
	"Microsoft YaHei UI", "Microsoft YaHei", "微软雅黑",
	"Noto Sans CJK SC", "Noto Sans SC", "Source Han Sans SC",
	"PingFang SC", "Hiragino Sans GB", "WenQuanYi Micro Hei",
	"SimHei", "SimSun",
]

const COLORS := {
	"bg": Color("0b141a"),
	"panel": Color("15222b"),
	"inner": Color("1c2b32"),
	"line": Color("3b565d"),
	"text": Color("e1e3d6"),
	"muted": Color("9bafad"),
	"dim": Color("7f9390"),
	"accent": Color("a4c6a8"),
	"amber": Color("d9b983"),
	"bad": Color("e1a28f"),
}

const TOKENS_PATH := "res://data/maker_tokens.json"
const FONT_CONFIG_PATH := "res://data/ui/font_config.json"
static var _locale_code := "zh_CN"
static var _font_config: Dictionary = {}
static var _font_config_loaded := false

## 基础字号：比之前整体放大一档，行距也放宽
const BASE_SIZE := 17
const LINE_SPACING := 8

## 内嵌字体优先：Web 版没有系统字体，必须靠打包内的 TTF。
## 系统字体作为后备（桌面端如果内嵌字体缺字，还能退化）。
## 这两个文件与 Maker dev-kit 里的 FusionPixel / NotoSansSC-Black 逐字节一致（SHA256 见令牌表）。
const EMBEDDED_FONT := "res://fonts/FusionPixel-zh-hans.ttf"
const EMBEDDED_FALLBACK := "res://fonts/NotoSansSC-Black.ttf"

## ─────────── Maker 令牌访问 ───────────

static var _tokens: Dictionary = {}
static var _tokens_loaded := false

static func set_locale_code(code: String) -> void:
	_locale_code = "en" if code == "en" else "zh_CN"
	_tokens_loaded = false

static func locale_code() -> String:
	return _locale_code

static func font_config() -> Dictionary:
	if _font_config_loaded:
		return _font_config
	_font_config_loaded = true
	if FileAccess.file_exists(FONT_CONFIG_PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(FONT_CONFIG_PATH))
		if parsed is Dictionary:
			_font_config = parsed
	return _font_config

static func tokens() -> Dictionary:
	if _tokens_loaded:
		return _tokens
	_tokens_loaded = true
	if FileAccess.file_exists(TOKENS_PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(TOKENS_PATH))
		if parsed is Dictionary:
			_tokens = parsed
	return _tokens

static func space(name: String) -> int:
	var s: Dictionary = tokens().get("spacing", {})
	if s.has(name):
		return int(s[name])
	return 12

static func radius(name: String) -> int:
	var r: Dictionary = tokens().get("radius", {})
	if r.has(name):
		return int(r[name])
	return 4

static func font_size(name: String) -> int:
	var f: Dictionary = tokens().get("font_size", {})
	if f.has(name):
		return int(f[name])
	return BASE_SIZE

static func font_family(name: String) -> String:
	var f: Dictionary = tokens().get("font_family", {})
	return str(f.get(name, ""))

## 内嵌字体优先：Web 版没有系统字体，必须靠打包内的 TTF。
## 系统字体作为后备（桌面端如果内嵌字体缺字，还能退化）。
## 这两个文件与 Maker dev-kit 里的 FusionPixel / NotoSansSC-Black 逐字节一致（SHA256 见令牌表）。
##
## 关键：headless / 打包版没有编辑器的 .import 资源，`load("res://x.ttf")` 会失败。
## 所以这里直接用原始字节构造 FontFile —— 只要文件在包里就能装，不依赖导入。
static func _font_from_file(path: String) -> Font:
	if path.get_extension().to_lower() == "fnt" and ResourceLoader.exists(path):
		var bitmap := ResourceLoader.load(path) as Font
		if bitmap != null:
			return bitmap
	if ResourceLoader.exists(path):
		var imported := ResourceLoader.load(path) as Font
		if imported != null:
			_font_log(path, "resource", imported)
			return imported
	var raw := FileAccess.get_file_as_bytes(path)
	if raw.is_empty():
		return null
	var ff := FontFile.new()
	ff.data = raw
	ff.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	ff.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	_font_log(path, "raw-bytes", ff)
	return ff

## 导出包（PCK）里源文件会被 remap 到 .godot/imported/*.fontdata，
## FileAccess.file_exists() 对源路径可能返回 false，必须同时看 ResourceLoader。
static func _font_available(path: String) -> bool:
	return ResourceLoader.exists(path) or FileAccess.file_exists(path)

static var _font_logged: bool = false

static func _font_log(path: String, how: String, font: Font) -> void:
	if _font_logged:
		return
	_font_logged = true
	var cjk: bool = font != null and font.has_char(0x8017)
	print("FONT_CHAIN_PRIMARY path=", path, " via=", how, " cjk=", cjk)

static func load_font() -> Font:
	var chain: Array = []
	var config := font_config()
	var profile: Dictionary = (config.get("profiles", {}) as Dictionary).get(str(config.get("default_profile", "humanist_sans")), {})
	var language: Dictionary = profile.get(_locale_code, profile.get("zh_CN", {}))
	var primary := str(language.get("primary", EMBEDDED_FONT))
	var paths: Array = []
	if not primary.is_empty():
		paths.append(primary)
	paths.append(EMBEDDED_FALLBACK)
	for path in paths:
		if not _font_available(path):
			continue
		var f := _font_from_file(path)
		if f != null:
			chain.append(f)
	if primary.get_extension().to_lower() == "fnt" and not chain.is_empty():
		return chain[0]
	if not chain.is_empty():
		var fb := FontVariation.new()
		fb.base_font = chain[0]
		var fallbacks: Array = []
		for i in range(1, chain.size()):
			fallbacks.append(chain[i])
		var sys := SystemFont.new()
		var configured_fallbacks: Array = language.get("fallback_system", FONT_CANDIDATES)
		sys.font_names = PackedStringArray(configured_fallbacks)
		sys.allow_system_fallback = true
		fallbacks.append(sys)
		fb.fallbacks = fallbacks
		return fb
	# 兜底：纯系统字体
	var font := SystemFont.new()
	font.font_names = PackedStringArray(FONT_CANDIDATES)
	font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	font.allow_system_fallback = true
	return font

static func build() -> Theme:
	var t := Theme.new()
	var font := load_font()
	t.default_font = font
	if font != null:
		ThemeDB.fallback_font = font
	var config := font_config()
	var profile: Dictionary = (config.get("profiles", {}) as Dictionary).get(str(config.get("default_profile", "humanist_sans")), {})
	var language: Dictionary = profile.get(_locale_code, profile.get("zh_CN", {}))
	t.default_font_size = int(round(float(BASE_SIZE) * float(language.get("size_scale", 1.0))))

	for type in ["Label", "Button", "OptionButton", "LineEdit", "RichTextLabel", "CheckButton", "CheckBox"]:
		t.set_color("font_color", type, COLORS.text)
		t.set_font("font", type, font)
	t.set_color("font_color", "Label", COLORS.text)
	t.set_color("font_placeholder_color", "LineEdit", COLORS.dim)
	t.set_color("default_color", "RichTextLabel", COLORS.text)

	# 行距：RichTextLabel 用 line_separation，Label 用 line_spacing
	var line_spacing := int(language.get("line_spacing", LINE_SPACING))
	t.set_constant("line_separation", "RichTextLabel", line_spacing)
	t.set_constant("line_spacing", "Label", line_spacing)

	# 内衬：间距取 Maker 令牌 sm(8) / md(12)，不再散落硬编码
	var pad_x := space("md")
	var pad_y := space("sm")
	var r := radius("lg")
	t.set_stylebox("panel", "PanelContainer", _style(COLORS.panel, COLORS.line, r, pad_x, pad_y))
	t.set_stylebox("normal", "Button", _style(COLORS.inner, COLORS.line, r, pad_x, pad_y))
	t.set_stylebox("hover", "Button", _style(Color("2d474c"), COLORS.accent, r, pad_x, pad_y))
	t.set_stylebox("pressed", "Button", _style(Color("344c43"), COLORS.accent, r, pad_x, pad_y))
	t.set_stylebox("focus", "Button", _style(COLORS.inner, COLORS.amber, r, pad_x, pad_y))
	t.set_stylebox("disabled", "Button", _style(Color("152329"), Color("2b3c40"), r, pad_x, pad_y))
	t.set_stylebox("normal", "OptionButton", _style(COLORS.inner, COLORS.line, r, pad_x, pad_y))
	t.set_stylebox("hover", "OptionButton", _style(Color("2d474c"), COLORS.accent, r, pad_x, pad_y))
	t.set_stylebox("normal", "LineEdit", _style(COLORS.bg, COLORS.line, r, pad_x, pad_y))
	t.set_stylebox("focus", "LineEdit", _style(COLORS.bg, COLORS.amber, r, pad_x, pad_y))
	t.set_stylebox("background", "ProgressBar", _style(COLORS.bg, COLORS.line, radius("sm"), 0, 0))
	t.set_stylebox("fill", "ProgressBar", _style(COLORS.accent, COLORS.accent, radius("sm"), 0, 0))
	return t

static func apply(control: Control) -> void:
	if control == null:
		return
	control.theme = build()

static func _style(fill: Color, border: Color, radius_px: int = 4,
		pad_x: int = 10, pad_y: int = 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius_px)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s

## 检查系统里到底有没有可用的 CJK 字体（诊断用）
static func available_fonts() -> Array:
	var out: Array = []
	for candidate in FONT_CANDIDATES:
		if OS.get_system_font_path(candidate) != "":
			out.append(candidate)
	return out

## 令牌表是否真的加载到了（探针用：证明布局尺度来自 Maker 资产而不是硬编码）
static func tokens_ready() -> bool:
	var t := tokens()
	return not t.is_empty() and t.has("spacing") and t.has("provenance")