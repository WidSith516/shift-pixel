import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\maker_assets_probe.gd")
s = p.read_text(encoding="utf-8")

s = s.replace(
    '\tcheck(ResourceLoader.exists(THEME.EMBEDDED_FONT), "embedded_font_exists")\n'
    '\tcheck(ResourceLoader.exists(THEME.EMBEDDED_FALLBACK), "fallback_font_exists")',
    '\t# 打包版与 headless 都没有 .import 资源，只能用文件是否存在来判断。\n'
    '\tcheck(FileAccess.file_exists(THEME.EMBEDDED_FONT), "embedded_font_exists")\n'
    '\tcheck(FileAccess.file_exists(THEME.EMBEDDED_FALLBACK), "fallback_font_exists")\n'
    '\tcheck(FileAccess.get_file_as_bytes(THEME.EMBEDDED_FONT).size() > 1000000, "embedded_font_bytes")\n'
    '\t# 内嵌字体必须真的被装上（而不是悄悄退回系统字体）\n'
    '\tvar embedded_ok := false\n'
    '\tvar probe_font := THEME._font_from_file(THEME.EMBEDDED_FONT)\n'
    '\tif probe_font != null:\n'
    '\t\tembedded_ok = probe_font.get_string_size("居民", HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x > 20.0\n'
    '\tcheck(embedded_ok, "embedded_font_parses_and_renders")')

s = s.replace(
    '\t\tcheck(flat.get_corner_radius_all() == THEME.radius("lg"), "panel_radius_from_token:%d" % flat.get_corner_radius_all())',
    '\t\tcheck(int(flat.corner_radius_top_left) == THEME.radius("lg"), "panel_radius_from_token:%d" % int(flat.corner_radius_top_left))')

p.write_text(s, encoding="utf-8")
print("probe updated")