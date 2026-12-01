import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\game_shell.gd")
s = p.read_text(encoding="utf-8")

old = ''' guide_bar_progress=_label("",12,C.accent);guide_bar_progress.custom_minimum_size.x=64;row.add_child(guide_bar_progress)
 var col=VBoxContainer.new();col.add_theme_constant_override("separation",1);col.size_flags_horizontal=SIZE_EXPAND_FILL;row.add_child(col)
 guide_bar_title=_label("",14,C.text);col.add_child(guide_bar_title)
 guide_bar_hint=_wrap("",12,C.muted);col.add_child(guide_bar_hint)'''
new = ''' guide_bar_progress=_label("",12,C.accent);guide_bar_progress.custom_minimum_size.x=58;row.add_child(guide_bar_progress)
 guide_bar_title=_label("",14,C.text);guide_bar_title.custom_minimum_size.x=190;row.add_child(guide_bar_title)
 # 提示压成单行：引导条常驻，多一行就吃掉 3D 场景的高度，
 # 验收里"场景必须是主区域"（面积占比 >40%）会被挤掉。
 guide_bar_hint=_label("",12,C.muted);guide_bar_hint.size_flags_horizontal=SIZE_EXPAND_FILL
 guide_bar_hint.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;guide_bar_hint.clip_text=true
 row.add_child(guide_bar_hint)'''
assert old in s
s = s.replace(old, new, 1)

# guide_bar 自己也要收紧内衬，避免默认 style 撑高
old2 = ''' guide_bar=PanelContainer.new()
 guide_bar.add_theme_stylebox_override("panel",_style(Color("25332d"),Color("698971"),4))
 parent.add_child(guide_bar)'''
new2 = ''' guide_bar=PanelContainer.new()
 var bar_style:=_style(Color("25332d"),Color("698971"),4)
 bar_style.content_margin_top=4;bar_style.content_margin_bottom=4
 guide_bar.add_theme_stylebox_override("panel",bar_style)
 parent.add_child(guide_bar)'''
assert old2 in s
s = s.replace(old2, new2, 1)

p.write_text(s, encoding="utf-8")
print("guide bar compacted to single row")