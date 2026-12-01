from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\game_shell.gd")
src = p.read_text(encoding="utf-8")

# 加按钮
old = ''' header.add_child(_button("协作",func():_show_cooperation()))'''
new = ''' header.add_child(_button("精神",func():_show_psyche()))
 header.add_child(_button("协作",func():_show_cooperation()))'''
if old in src:
    src = src.replace(old, new, 1)
    print("button added")
else:
    print("A NOT FOUND")

# 加方法
fn = '''
## 精神分析面板
func _show_psyche() -> void:
 _close_modal()
 var col=_modal("精神分析")
 var roster=sim.state.get("residents",[])
 # 初始化 collapse 状态
 var cs=preload("res://collapse_system.gd")
 for p in roster: cs.init_person(p)
 var panel=preload("res://psyche_panel.gd").new()
 panel.setup(roster)
 panel.custom_minimum_size=Vector2(980,600)
 panel.closed.connect(_close_modal)
 col.add_child(panel)

'''
anchor = "## 协作面板"
if anchor in src:
    src = src.replace(anchor, fn + anchor, 1)
    print("method added")
else:
    print("B NOT FOUND")
p.write_text(src, encoding="utf-8")
print("done")
