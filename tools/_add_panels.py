from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\game_shell.gd")
src = p.read_text(encoding="utf-8")

# 在 header 加两个按钮
old = ''' header.add_child(_button("排班预览",func():_show_schedule_preview()))'''
new = ''' header.add_child(_button("采集",func():_show_collection()))
 header.add_child(_button("库存",func():_show_inventory()))
 header.add_child(_button("排班预览",func():_show_schedule_preview()))'''
if old in src:
    src = src.replace(old, new, 1)
    print("buttons added")
else:
    print("A NOT FOUND")

# 加 _show_collection / _show_inventory
fn = '''
## 采集面板
func _show_collection() -> void:
 _close_modal()
 var col=_modal("采集")
 var panel=preload("res://collection_panel.gd").new()
 panel.setup(survival.resource if survival!=null else null, sim.state.get("residents",[]), sim.state.get("manifest",{}))
 panel.custom_minimum_size=Vector2(1000,620)
 panel.closed.connect(_close_modal)
 panel.collection_done.connect(func(r):
  var n:=0
  for h in r.get("harvested",[]):
   n+=int(h.amount)-int(h.get("lost",0))
  _notify("采集完成：带回 %d 件" % n)
  _refresh_all())
 col.add_child(panel)

## 库存面板
func _show_inventory() -> void:
 _close_modal()
 var col=_modal("库存")
 var panel=preload("res://inventory_panel.gd").new()
 panel.setup(survival.resource if survival!=null else null, sim.state.get("manifest",{}))
 panel.custom_minimum_size=Vector2(1000,620)
 panel.closed.connect(_close_modal)
 panel.registered.connect(func(r):
  _notify("登记 %d 堆 / %d 件" % [int(r.get("registered_stacks",0)),int(r.get("registered_units",0))])
  _refresh_all())
 col.add_child(panel)

'''
anchor = "func _show_schedule_preview() -> void:"
if anchor in src:
    src = src.replace(anchor, fn + anchor, 1)
    print("show functions added")
else:
    print("B NOT FOUND")

p.write_text(src, encoding="utf-8")
print("done")
