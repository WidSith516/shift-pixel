from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\game_shell.gd")
src = p.read_text(encoding="utf-8")
old = ''' header.add_child(_button("外面",func():_show_external()))'''
new = ''' header.add_child(_button("协作",func():_show_cooperation()))
 header.add_child(_button("外面",func():_show_external()))'''
if old in src:
    src = src.replace(old, new, 1)
    print("coop button added")
else:
    print("A NOT FOUND")

fn = '''
## 协作面板
func _show_cooperation() -> void:
 _close_modal()
 var col=_modal("协作")
 var panel=preload("res://cooperation_panel.gd").new()
 panel.setup(sim.state.get("residents",[]))
 panel.custom_minimum_size=Vector2(1020,640)
 panel.closed.connect(_close_modal)
 col.add_child(panel)

'''
anchor = "## 外部区域面板"
if anchor in src:
    src = src.replace(anchor, fn + anchor, 1)
    print("show_cooperation added")
else:
    print("B NOT FOUND")
p.write_text(src, encoding="utf-8")
print("done")
