import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\game_shell.gd")
s = p.read_text(encoding="utf-8")

old = ''' row.add_child(_button("跳过",func():guide.skip();_refresh_guide()))
 row.add_child(_button("重做",func():guide.restart();_refresh_guide()))'''
new = ''' var skip_btn=_button("跳过",func():guide.skip();_refresh_guide())
 skip_btn.custom_minimum_size.y=22;skip_btn.add_theme_font_size_override("font_size",11);row.add_child(skip_btn)
 var redo_btn=_button("重做",func():guide.restart();_refresh_guide())
 redo_btn.custom_minimum_size.y=22;redo_btn.add_theme_font_size_override("font_size",11);row.add_child(redo_btn)'''
assert old in s, "guide buttons not found"
s = s.replace(old, new, 1)

# 状态条本身的字号也收一档，整行高度跟着降
s = s.replace('sys_event_label=_label("",12,C.amber)', 'sys_event_label=_label("",11,C.amber)')
s = s.replace('sys_social_label=_label("",12,C.text)', 'sys_social_label=_label("",11,C.text)')
s = s.replace('sys_econ_label=_label("",12,C.accent)', 'sys_econ_label=_label("",11,C.accent)')
s = s.replace('sys_grade_label=_label("",12,C.amber)', 'sys_grade_label=_label("",11,C.amber)')

p.write_text(s, encoding="utf-8")
print("guide buttons + strip fonts shrunk")