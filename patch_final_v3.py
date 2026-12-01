from pathlib import Path
p=Path(r'D:\shift-pixel\prototype\game_shell.gd')
s=p.read_text(encoding='utf-8')
s=s.replace('''  list.item_selected.connect(func(i):
   selected_event=events[i]
   detail.text=_event_text(selected_event)
   if not ecology.running:guide.accept("inspect_event")
  )''','''  list.item_selected.connect(func(i):
   selected_event=events[i]
   detail.text=_event_text(selected_event)
  )''')
s=s.replace('''   var e=selected_event.duplicate(true)
   _close_modal()
   if not ecology.running:_seek_time(float(e.time));time_slider.set_value_no_signal(float(e.time))''','''   var e=selected_event.duplicate(true)
   if not ecology.running:guide.accept("inspect_event")
   _close_modal()
   if not ecology.running:_seek_time(float(e.time));time_slider.set_value_no_signal(float(e.time))''')
p.write_text(s,encoding='utf-8')

p=Path(r'D:\shift-pixel\prototype\ecology_runtime.gd')
s=p.read_text(encoding='utf-8')
s=s.replace('''   if not a.done:
    a.label="时段结束 / 未完成"
    _event("unfinished",[id],sim.resident(id).name+"在截止时间未完成活动，因此不记岗位产出。",a.station)
   if not a.done:
    a.label="时段结束 / 未完成"
    _event("unfinished",[id],sim.resident(id).name+"在截止时没有完成该活动；不记岗位产出。",a.station)''','''   if not a.done:
    a.label="时段结束 / 未完成"
    _event("unfinished",[id],sim.resident(id).name+"在截止时没有完成该活动；不记岗位产出。",a.station)''')
s=s.replace('if a.wait>1.2:_yield(a)','if a.wait>1.2 and (str(a.id)>blocker or str(actors[blocker].status) not in ["walking","idle_walk"]):_yield(a)')
p.write_text(s,encoding='utf-8')
print('final patch applied')
