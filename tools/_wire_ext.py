from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\game_shell.gd")
src = p.read_text(encoding="utf-8")
old = ''' header.add_child(_button("采集",func():_show_collection()))'''
new = ''' header.add_child(_button("外面",func():_show_external()))
 header.add_child(_button("采集",func():_show_collection()))'''
if old in src:
    src = src.replace(old, new, 1)
    print("external button added")
else:
    print("A NOT FOUND")

fn = '''
## 外部区域面板
func _show_external() -> void:
 _close_modal()
 var col=_modal("外面")
 var panel=preload("res://external_panel.gd").new()
 panel.setup(int(sim.state.get("seed",0)))
 panel.custom_minimum_size=Vector2(1000,620)
 panel.closed.connect(_close_modal)
 panel.returned.connect(func(r):
  var n:=0
  for p in r.get("picked",[]):
   n+=int(p.amount)-int(p.get("lost",0))
  _notify("从%s回来：带回 %d 件" % [str(r.get("zone","")), n])
  _refresh_all())
 col.add_child(panel)

'''
anchor = "## 采集面板"
if anchor in src:
    src = src.replace(anchor, fn + anchor, 1)
    print("show_external added")
else:
    print("B NOT FOUND")
p.write_text(src, encoding="utf-8")
print("done")
