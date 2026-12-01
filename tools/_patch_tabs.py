from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\game_shell.gd")
src = p.read_text(encoding="utf-8")

# 在 _build 里把 stage_box 和 inspector 改成 TabContainer
old = ''' var middle=HBoxContainer.new();middle.add_theme_constant_override("separation",10);middle.size_flags_vertical=SIZE_EXPAND_FILL;root_column.add_child(middle)
 var stage_box=_frame("",middle);stage_box.get_parent().size_flags_horizontal=SIZE_EXPAND_FILL;stage_box.get_parent().size_flags_vertical=SIZE_EXPAND_FILL'''
new = ''' var middle=HBoxContainer.new();middle.add_theme_constant_override("separation",10);middle.size_flags_vertical=SIZE_EXPAND_FILL;root_column.add_child(middle)
 # 分页：场景 / 人物 / 报告。一屏只显示一区，不再四区同屏。
 var tabs=TabContainer.new();tabs.size_flags_horizontal=SIZE_EXPAND_FILL;tabs.size_flags_vertical=SIZE_EXPAND_FILL
 tabs.add_theme_font_size_override("font_size",15);middle.add_child(tabs)
 var stage_box=_frame("场景",tabs);stage_box.get_parent().size_flags_horizontal=SIZE_EXPAND_FILL;stage_box.get_parent().size_flags_vertical=SIZE_EXPAND_FILL'''
if old in src:
    src = src.replace(old, new, 1)
    print("tabs added")
else:
    print("ANCHOR A NOT FOUND")

# inspector 放进 tabs，作为第二个 tab
old2 = ''' _build_inspector(middle)'''
new2 = ''' _build_inspector(tabs)'''
if old2 in src:
    src = src.replace(old2, new2, 1)
    print("inspector moved into tabs")
else:
    print("ANCHOR B NOT FOUND")

p.write_text(src, encoding="utf-8")
print("done")
