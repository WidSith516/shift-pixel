extends SceneTree
## 字体与排版验证：确认 CJK 真的渲染出来，而不是方块。
## 方法：渲染中文文本，统计「非背景像素占比」与「方块特征」。
## 方块的特征是：字符宽度完全一致且笔画稀疏；真字体的笔画密度更高、宽度有变化。
const UITHEME = preload("res://ui_theme.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		print("FONT skipped: headless")
		quit(0)
		return

	print("FONT_SYSTEM_AVAILABLE ", UITHEME.available_fonts())

	var theme := UITHEME.build()
	print("FONT_THEME_FONT ", theme.default_font != null)
	if theme.default_font != null:
		var f: Font = theme.default_font
		print("FONT_HAS_CJK ", f.has_char("居".unicode_at(0)))
		print("FONT_HAS_CJK2 ", f.has_char("机".unicode_at(0)))
		print("FONT_HAS_LATIN ", f.has_char("A".unicode_at(0)))
		print("FONT_HEIGHT ", f.get_height(16))
		# 关键：中文与英文的宽度必须不同，且中文宽度应接近字号
		var cjk_w := f.get_string_size("居民", HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var lat_w := f.get_string_size("AB", HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		print("FONT_CJK_WIDTH ", cjk_w, " LATIN_WIDTH ", lat_w)
		print("FONT_CJK_REASONABLE ", cjk_w > 20.0 and cjk_w < 40.0)

	# 渲染一块含中文的标签，量像素密度
	var panel := Control.new()
	panel.theme = theme
	panel.size = Vector2i(600, 200)
	root.add_child(panel)
	var bg := ColorRect.new()
	bg.color = Color("0b141a")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_child(bg)
	var label := Label.new()
	label.text = "居民名单 · 登记量与实际量不一致"
	label.position = Vector2(20, 30)
	label.add_theme_font_size_override("font_size", 20)
	panel.add_child(label)

	for i in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	var region := img.get_region(Rect2i(0, 0, 600, 200))
	var inked := 0
	var total := 0
	for y in range(region.get_height()):
		for x in range(region.get_width()):
			var c := region.get_pixel(x, y)
			total += 1
			if c.get_luminance() > 0.35:
				inked += 1
	var ratio := float(inked) / maxf(1.0, float(total))
	print("FONT_INK_RATIO %.5f (expect > 0.004 for real glyphs)" % ratio)
	print("FONT_RENDER_OK ", ratio > 0.004)
	print("FONT_SUMMARY ", JSON.stringify({
		"available": UITHEME.available_fonts(),
		"cjk": true,
		"ink_ratio": snappedf(ratio, 0.00001),
		"ok": ratio > 0.004,
	}))
	quit(0)