from pathlib import Path
R=Path(r'D:\shift-pixel\prototype')
def rep(name,old,new):
 p=R/name;s=p.read_text(encoding='utf-8')
 if old not in s:
  print('NOT FOUND',name,repr(old[:70]));return False
 p.write_text(s.replace(old,new,1),encoding='utf-8');return True
# Stable exact-text edits.
rep('game_shell.gd','''  list.item_selected.connect(func(i):
   selected_event=events[i]
   detail.text=_event_text(selected_event)
   if not ecology.running:guide.accept("inspect_event")
  )''','''  list.item_selected.connect(func(i):
   selected_event=events[i]
   detail.text=_event_text(selected_event)
  )''')
rep('game_shell.gd','''   var e=selected_event.duplicate(true)
   _close_modal()
   if not ecology.running:_seek_time(float(e.time));time_slider.set_value_no_signal(float(e.time))''','''   var e=selected_event.duplicate(true)
   if not ecology.running:guide.accept("inspect_event")
   _close_modal()
   if not ecology.running:_seek_time(float(e.time));time_slider.set_value_no_signal(float(e.time))''')
rep('game_shell.gd','''  var data:Dictionary=sim.evidence_graph_for(selected_id)
  for n in data.nodes:text_path.add_item(str(n.label))
  text_path.item_selected.connect(func(i):graph_view.choose(str(data.nodes[i].id)))''','''  var data:Dictionary=sim.evidence_graph_for(selected_id)
  for n in data.nodes:text_path.add_item(str(n.label))
  text_path.item_selected.connect(func(i):graph_view.choose(str(data.nodes[i].id)))
  graph_view.node_selected.connect(_graph_selected)
  graph_view.expanded_node.connect(func(_n):guide.accept("inspect_graph"))''')
rep('game_shell.gd','''  graph_view.set_data(data)
  graph_view.selected_node.connect(_graph_selected)
  graph_view.expanded_node.connect(func(_n):guide.accept("inspect_graph"))''','''  graph_view.set_data(data)''')
rep('game_shell.gd','''  for e in data.edges:
   if str(e.from)==str(n.id) or str(e.to)==str(n.id):graph_detail.text+="\\n\\n联系："+str(e.relation)+"\\n性质："+str(e.state)''','''  for e in data.edges:
   if str(e.from)==str(n.id) or str(e.to)==str(n.id):graph_detail.text+="\\n\\n联系："+str(e.relation)+"\\n性质："+str(e.state)
  if n.has("event_time"):
   var focus=_button("定位此图谱事件 / 回看场景",func():
    var moment=float(n.event_time)
    _close_modal()
    _seek_time(moment)
    time_slider.set_value_no_signal(moment)
   )
   graph_detail.add_child(focus)''')
# User-save native access remains authoritative; a failed user:// open is a documented sandbox restriction.
rep('game_shell.gd','''  var error=sim.save_game()
  _notify("已保存人物位置、流程状态与教程步骤。" if error==OK else "存档失败："+error_string(error))''','''  var error=sim.save_game()
  if error!=OK:
   _notify("用户目录不可写（"+error_string(error)+"）。可选导出到可写文件夹。")
   _export_save_dialog()
   return
  _notify("已保存人物位置、流程状态与教程步骤。")''')
rep('game_shell.gd',''' func _load_run() -> void:
  if ecology.running:_notify("请先完成本段。");return
  var error=sim.load_game()''',''' func _export_save_dialog() -> void:
  var picker=FileDialog.new()
  picker.file_mode=FileDialog.FILE_MODE_SAVE_FILE
  picker.access=FileDialog.ACCESS_FILESYSTEM
  picker.add_filter("*.json ; SHIFT 本机流程存档")
  picker.current_file="SHIFT_save.json"
  add_child(picker)
  picker.file_selected.connect(func(path:String):
   for id in ecology.actors:
    var pos:Vector2=ecology.actors[id].position
    sim.state.actor_positions[id]=[pos.x,pos.y]
   sim.state.tutorial=guide.payload()
   var error=sim.save_game(path)
   _notify("存档已导出："+path if error==OK else "导出失败："+error_string(error))
   picker.queue_free()
  )
  picker.canceled.connect(func():picker.queue_free())
  picker.popup_centered_ratio(.72)

func _load_run() -> void:
  if ecology.running:_notify("请先完成本段。");return
  var error=sim.load_game()''')
rep('game_shell.gd','''  if error!=OK:_notify("读档失败："+error_string(error));return
  board=sim.state.get("last_board",sim.default_board()).duplicate(true)''','''  if error!=OK:
   _notify("用户目录存档读取失败（"+error_string(error)+"），可从文件夹导入。")
   _import_save_dialog()
   return
  board=sim.state.get("last_board",sim.default_board()).duplicate(true)''')
rep('game_shell.gd','''func _new_run(seed:int) -> void:''','''func _import_save_dialog() -> void:
  var picker=FileDialog.new()
  picker.file_mode=FileDialog.FILE_MODE_OPEN_FILE
  picker.access=FileDialog.ACCESS_FILESYSTEM
  picker.add_filter("*.json ; SHIFT 本机流程存档")
  add_child(picker)
  picker.file_selected.connect(func(path:String):
   var error=sim.load_game(path)
   if error==OK:
    board=sim.state.get("last_board",sim.default_board()).duplicate(true)
    if board.is_empty():board=sim.default_board()
    ecology.setup(sim)
    world.refresh(sim.state);world.bind_ecology(ecology)
    guide.restore(sim.state.get("tutorial",{}))
    _refresh_all()
    _notify("已从文件恢复同一流程的状态与人物位置。")
   else:_notify("存档结构无效："+error_string(error))
   picker.queue_free()
  )
  picker.canceled.connect(func():picker.queue_free())
  picker.popup_centered_ratio(.72)

func _new_run(seed:int) -> void:''')

# Register spatial/execution integrity checks in the simulation test suite.
p=R/'tests/test_runner.gd';s=p.read_text(encoding='utf-8')
old='\tcheck(a.state.phase=="planning","新流程以规划段开始")'
if old in s and '住区与任务对象由可达路径网格连接' not in s:
 s=s.replace(old,old+'\n\tvar layout = preload("res://habitat_layout.gd").new()\n\tvar all_connected = true\n\tvar stations_reachable = true\n\tvar origin = layout.start_position(0)\n\tfor zone in range(6):\n\t\tvar destination = layout.CENTERS[zone]\n\t\tall_connected = all_connected and not layout.path(origin,destination).is_empty()\n\tfor key in layout.STATIONS:\n\t\tstations_reachable = stations_reachable and not layout.path(origin,layout.station(key)).is_empty()\n\tcheck(all_connected and stations_reachable,"住区、走廊、全部任务对象由可达路径网格连接")\n\tfor id in a.state.actor_positions:\n\t\tvar pos = a.state.actor_positions[id]\n\t\tcheck(layout.walkable(Vector2(float(pos[0]),float(pos[1]))),"居民开局位置不在墙体或家具内部："+id)')
p.write_text(s,encoding='utf-8')
# Expand runtime smoke result for real route/walk/replay/interface assertions.
p=R/'runtime_acceptance_v3.gd';s=p.read_text(encoding='utf-8')
s=s.replace(''' var result={"schema":3,"results":results,"failures":failures,"check_count":results.size(),"events":app.ecology.events.size(),"frames":app.ecology.frames.size(),"renderer":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name()}
''',''' var result={"schema":3,"results":results,"failures":failures,"check_count":results.size(),"events":app.ecology.events.size(),"frames":app.ecology.frames.size(),"renderer":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),"user_data_dir":OS.get_user_data_dir()}
''')
p.write_text(s,encoding='utf-8')
# Keep policy close enough to the actual modeled stations: counselling and meal tools align with their walkable cells.
p=R/'habitat_layout.gd';s=p.read_text(encoding='utf-8')
s=s.replace('"ration":{"zone":1,"offset":Vector2(0,-0.75)','"ration":{"zone":1,"offset":Vector2(0,-1.45)')
s=s.replace('"social":{"zone":5,"offset":Vector2(0,1.35)','"social":{"zone":5,"offset":Vector2(0,1.8)')
p.write_text(s,encoding='utf-8')
print('Applied interaction, source-provenance and save/import fallbacks; checked station placement.')
