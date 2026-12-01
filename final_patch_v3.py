from pathlib import Path
R=Path(r'D:\shift-pixel\prototype')
def rep(name,old,new,required=True):
 p=R/name;s=p.read_text(encoding='utf-8')
 if old not in s:
  if required:print('NOT FOUND',name,repr(old[:80]))
  return False
 p.write_text(s.replace(old,new,1),encoding='utf-8');return True

# Remove first redundant unfinished event, preserving one per unfinished resident.
rep('ecology_runtime.gd',
'''   if not a.done:
    a.label="时段结束 / 未完成"
    _event("unfinished",[id],sim.resident(id).name+"在截止时间未完成活动，因此不记岗位产出。",a.station)
''','')
# Equal-priority walkers break deadlocks: exactly one yields on a shared corridor.
rep('ecology_runtime.gd','if a.wait>1.2:_yield(a)','if a.wait>1.2 and (str(a.id)>blocker or str(actors[blocker].status) not in ["walking","idle_walk"]):_yield(a)')
# Make unstarted assignment plans visible, commit routes before launch only.
# New game shell must await child SubViewport readiness before constructing its world.
rep('game_shell.gd',' _build()\n world.refresh(sim.state)',' _build()\n await get_tree().process_frame\n world.refresh(sim.state)')
# Make the actual selected report/source step required before tutorial advances.
rep('game_shell.gd',
'''  for r in reports:list.add_item(str(r.source)+"  /  "+str(r.kind))
  list.item_selected.connect(func(i):selected_report=reports[i];detail.text="[font_size=22]"+str(selected_report.source)+"[/font_size]\\n\\n"+str(selected_report.text)+"\\n\\n依据："+str(selected_report.basis)+"\\n\\n限制："+str(selected_report.limit))
  col.add_child(_button("核对这条材料的来源与限制",func():
   if selected_report.is_empty():_notify("先选择一条材料。");return
   guide.accept("inspect_report")
   detail.text+="\\n\\n[color=#a4c6a8]已阅读来源与限制。保留不确定，不把引述写成唯一事实。[/color]"
  ))''',
'''  for r in reports:list.add_item(str(r.source)+"  /  "+str(r.kind))
  list.item_selected.connect(func(i):
   selected_report=reports[i]
   detail.text="[font_size=22]"+str(selected_report.source)+"[/font_size]\\n\\n"+str(selected_report.text)+"\\n\\n依据："+str(selected_report.basis)+"\\n\\n限制："+str(selected_report.limit)
  )
  col.add_child(_button("核对这条材料的来源与限制",func():
   if selected_report.is_empty():_notify("先选择一条材料。");return
   guide.accept("inspect_report")
   detail.text+="\\n\\n[color=#a4c6a8]已阅读来源与限制。保留不确定，不把引述写成唯一事实。[/color]"
  ))''')
# Select a scene event then use locate to advance; controls do not skip tutorial steps.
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
# Replace brittle one-reports-per-idle save with explicit supported user directory feedback.
# GameShell delegates save/load to user://; PCK release acceptance will verify separately.
# Use direct recursive authored graph layout: parent-child hierarchy, no decorative trait-shaped rays.
graph=R/'mental_graph.gd';s=graph.read_text(encoding='utf-8')
start=s.index('func _layout() -> void:')
end=s.index('func all_visible() -> Array:',start)
layout='''func _layout() -> void:
 positions.clear()
 var children:Dictionary={}
 for n in nodes:children[str(n.id)]=[]
 for n in nodes:
  var parent=str(n.get("parent",""))
  if not parent.is_empty() and children.has(parent):children[parent].append(n)
 _place_tree(root_id,children,.04,.96,0)
func _weight(node_id:String,children:Dictionary,depth:int) -> float:
 if depth>=7:return 1.0
 var list:Array=children.get(node_id,[])
 if list.is_empty():return 1.0
 var total=0.0
 for child in list:total+=_weight(str(child.id),children,depth+1)
 return maxf(1.0,total)
func _place_tree(node_id:String,children:Dictionary,top:float,bottom:float,depth:int) -> void:
 if depth>7:return
 positions[node_id]=Vector2(.035+float(depth)*.112,(top+bottom)*.5)
 var list:Array=children.get(node_id,[])
 if list.is_empty():return
 var total=0.0
 for child in list:total+=_weight(str(child.id),children,depth+1)
 var cursor=top
 for child in list:
  var share=(bottom-top)*_weight(str(child.id),children,depth+1)/maxf(1.0,total)
  _place_tree(str(child.id),children,cursor,cursor+share,depth+1)
  cursor+=share
'''
s=s[:start]+layout+s[end:]
# Remove unrelated decorative boughs not attached to material.
block='''  for group in [[Vector2(.18,.18),Vector2(.45,.08),"经历"],[Vector2(.18,.52),Vector2(.6,.5),"当下"],[Vector2(.45,.75),Vector2(.9,.85),"回应与回环"]]:
   var a=_coord(group[0]);var b=_coord(group[1])
   _branch(origin,a,Color("657d7c"),3)
   draw_string(font,a+Vector2(0,-17),str(group[2]),HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("aabfb7"))
   # Recursive twig geometry is structural containment only, never evidence of a cause.
   _twig(a,b,3,Color("415a5b"))
'''
s=s.replace(block,'')
s=s.replace('custom_minimum_size=Vector2(620,450)','custom_minimum_size=Vector2(950,570)')
s=s.replace('var box=Rect2(p+Vector2(10,-28 if not leaf else -13),Vector2(145,42))','var box=Rect2(p+Vector2(8,-24 if not leaf else -12),Vector2(118,38))')
s=s.replace('draw_string(font,box.position+Vector2(7,16),label,HORIZONTAL_ALIGNMENT_LEFT,132,14,color)','draw_string(font,box.position+Vector2(6,15),label,HORIZONTAL_ALIGNMENT_LEFT,106,12,color)')
s=s.replace('draw_string(font,box.position+Vector2(7,33),str(n.confidence).left(15),HORIZONTAL_ALIGNMENT_LEFT,132,11,Color("a7b7b1"))','draw_string(font,box.position+Vector2(6,31),str(n.confidence).left(13),HORIZONTAL_ALIGNMENT_LEFT,106,10,Color("a7b7b1"))')
s=s.replace('"自相似分支 = 材料层级   虚线 = 可能关联   回线 = 制度反馈假说   滚轮缩放 / 右键平移 / 双击展开"','"树枝按实际材料父子关系生成；虚线为待验证关联；制度回环不等于个人宿命。滚轮缩放 / 右键平移 / 键盘方向键"')
graph.write_text(s,encoding='utf-8')
# Only let a node with an authored parent expand; root itself stays a focus node.
rep('mental_graph.gd','''   if expand and not n.has("parent"):
    opened[id]=not bool(opened.get(id,false))
    if not opened[id]:opened.erase(id)
    expanded_node.emit(n)''','''   if expand and not str(n.get("parent","")).is_empty() and not str(id).contains("/source") and not str(id).contains("/limit"):
    opened[id]=not bool(opened.get(id,false))
    if not opened[id]:opened.erase(id)
    expanded_node.emit(n)''')
print('Applied tutorial event/report gates and evidence-parent tree layout.')
