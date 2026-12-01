import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\game_shell.gd")
s = p.read_text(encoding="utf-8")

# 本文件里没有 playing / modal_layer：
#   - 暂停用现成的 _toggle_pause()
#   - 弹窗用 modal（Control）
old = '''  KEY_SPACE:
   playing=not playing
   _notify("已暂停" if not playing else "继续")
   get_viewport().set_input_as_handled()'''
new = '''  KEY_SPACE:
   _toggle_pause()
   get_viewport().set_input_as_handled()'''
assert old in s
s = s.replace(old, new, 1)

old2 = '''  KEY_ESCAPE:
   if is_instance_valid(modal_layer) and modal_layer.get_child_count()>0:
    _close_modal()
    get_viewport().set_input_as_handled()'''
new2 = '''  KEY_ESCAPE:
   if is_instance_valid(modal) and modal.visible:
    _close_modal()
    get_viewport().set_input_as_handled()'''
assert old2 in s
s = s.replace(old2, new2, 1)

p.write_text(s, encoding="utf-8")
print("hotkeys aligned with real members")