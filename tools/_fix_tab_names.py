from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\game_shell.gd")
src = p.read_text(encoding="utf-8")
# _frame 返回的是 VBoxContainer，其父是 PanelContainer。给 panel 起名。
old = ''' var stage_box=_frame("场景",tabs);stage_box.get_parent().size_flags_horizontal=SIZE_EXPAND_FILL;stage_box.get_parent().size_flags_vertical=SIZE_EXPAND_FILL'''
new = ''' var stage_box=_frame("场景",tabs);stage_box.get_parent().name="场景";stage_box.get_parent().size_flags_horizontal=SIZE_EXPAND_FILL;stage_box.get_parent().size_flags_vertical=SIZE_EXPAND_FILL'''
if old in src:
    src = src.replace(old, new, 1)
    print("scene tab named")
else:
    print("A NOT FOUND")

old2 = '''func _build_inspector(parent:Node) -> void:
 var col=_frame("OBSERVE / 人物与行动",parent)'''
new2 = '''func _build_inspector(parent:Node) -> void:
 var col=_frame("OBSERVE / 人物与行动",parent)
 col.get_parent().name="人物"'''
if old2 in src:
    src = src.replace(old2, new2, 1)
    print("person tab named")
else:
    print("B NOT FOUND")

p.write_text(src, encoding="utf-8")
print("done")
