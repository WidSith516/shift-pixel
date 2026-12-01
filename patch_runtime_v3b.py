from pathlib import Path
R=Path(r'D:\shift-pixel\prototype')
def edit(name,old,new,required=True):
 p=R/name;s=p.read_text(encoding='utf-8')
 if old not in s:
  if required: print('NOT FOUND',name,repr(old[:80]))
  return False
 p.write_text(s.replace(old,new,1),encoding='utf-8');return True

# Actual route control, truthful event gate and a sole end-of-round event.
edit('game_shell.gd',
'''  for spec in [["领取窗口",SIM.ROUTE_LABELS,SIM.ROUTES,"route"],["配给顺序",SIM.ALLOCATION_LABELS,SIM.ALLOCATIONS,"allocation"],["档案用途",SIM.RECORD_LABELS,SIM.RECORDS,"records"]]:
   var box=_frame(spec[0],policy_row);box.get_parent().size_flags_horizontal=SIZE_EXPAND_FILL
   var values:Array=spec[2]
   var key:String=spec[3]
   var option=_option(spec[1],func(i):_policy_changed(key,values,i))
   option.name="Policy_"+key''',
'''  for spec in [["领取窗口",SIM.ROUTE_LABELS,SIM.ROUTES,"route"],["配给顺序",SIM.ALLOCATION_LABELS,SIM.ALLOCATIONS,"allocation"],["档案用途",SIM.RECORD_LABELS,SIM.RECORDS,"records"]]:
   var box=_frame(spec[0],policy_row);box.get_parent().size_flags_horizontal=SIZE_EXPAND_FILL
   var values:Array=spec[2]
   var key:String=spec[3]
   var option=_option(spec[1],func(i):_policy_changed(key,values,i))
   option.name="Policy_"+key''')
edit('game_shell.gd',
'''  list.item_selected.connect(func(i):
   selected_event=events[i]
   detail.text=_event_text(selected_event)
   if not ecology.running:guide.accept("inspect_event")
  )''',
'''  list.item_selected.connect(func(i):
   selected_event=events[i]
   detail.text=_event_text(selected_event)
  )''')
edit('game_shell.gd',
'''   var e=selected_event.duplicate(true)
   _close_modal()
   if not ecology.running:_seek_time(float(e.time));time_slider.set_value_no_signal(float(e.time))''',
'''   var e=selected_event.duplicate(true)
   if not ecology.running:guide.accept("inspect_event")
   _close_modal()
   if not ecology.running:_seek_time(float(e.time));time_slider.set_value_no_signal(float(e.time))''')
# Make route signals id-stable and connect selections to actual policy change.
edit('game_shell.gd',
'''   var option=_option(spec[1],func(i):_policy_changed(key,values,i))
   option.name="Policy_"+key''',
'''   var option=_option(spec[1],func(i):_policy_changed(key,values,i))
   option.name="Policy_"+key''',required=False)

# Keep policy callbacks callable by tests and the actual OptionButton.
if 'func _policy_changed(key:String,values:Array,index:int) -> void:' not in (R/'game_shell.gd').read_text(encoding='utf-8'):
 p=R/'game_shell.gd';s=p.read_text(encoding='utf-8')
 mark='func _change_route(index:int) -> void:\n'
 s=s.replace(mark,'func _policy_changed(key:String,values:Array,index:int) -> void:\n if ecology.running or sim.state.phase!="planning":return\n if key=="route":_change_route(index)\n else:board[key]=values[index]\n\n'+mark,1);p.write_text(s,encoding='utf-8')

# Node hierarchy carries real parent/source containment; place by tree order rather than generic spokes.
p=R/'mental_graph.gd';s=p.read_text(encoding='utf-8')
start=s.index('func _layout() -> void:')
end=s.index('func all_visible() -> Array:',start)
layout='''func _layout() -> void:
 positions.clear()
 var children:Dictionary={}
 for n in nodes:children[str(n.id)]=[]
 for n in nodes:
  var parent=str(n.get("parent",""))
  if not parent.is_empty() and children.has(parent):children[parent].append(n)
 _place_tree(root_id,children,0.04,0.5,0)
func _weight(node_id:String,children:Dictionary,depth:int) -> float:
 if depth>=5:return 1.0
 var list:Array=children.get(node_id,[])
 if list.is_empty():return 1.0
 var total=0.0
 for child in list:total+=_weight(str(child.id),children,depth+1)
 return maxf(1.0,total)
func _place_tree(node_id:String,children:Dictionary,top:float,bottom:float,depth:int) -> void:
 if depth>5:return
 positions[node_id]=Vector2(.045+float(depth)*.15,(top+bottom)*.5)
 var list:Array=children.get(node_id,[])
 if list.is_empty():return
 var total=0.0
 for child in list:total+=_weight(str(child.id),children,depth+1)
 var cursor=top
 for child in list:
  var share=(bottom-top)*_weight(str(child.id),children,depth+1)/maxf(1,total)
  _place_tree(str(child.id),children,cursor,cursor+share,depth+1)
  cursor+=share
'''
s=s[:start]+layout+s[end:]
# Remove disconnected decorative branches. Visible growth is driven exclusively by authored/evidence nodes.
s=s.replace('  for group in [[Vector2(.18,.18),Vector2(.45,.08),"经历"],[Vector2(.18,.52),Vector2(.6,.5),"当下"],[Vector2(.45,.75),Vector2(.9,.85),"回应与回环"]]:\n   var a=_coord(group[0]);var b=_coord(group[1])\n   _branch(origin,a,Color("657d7c"),3)\n   draw_string(font,a+Vector2(0,-17),str(group[2]),HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("aabfb7"))\n   # Recursive twig geometry is structural containment only, never evidence of a cause.\n   _twig(a,b,3,Color("415a5b"))\n','')
# Node base layout width 1120+ for unclipped branching cards.
s=s.replace('custom_minimum_size=Vector2(620,450)','custom_minimum_size=Vector2(1040,610)')
s=s.replace('var box=Rect2(p+Vector2(10,-28 if not leaf else -13),Vector2(145,42))','var box=Rect2(p+Vector2(8,-24 if not leaf else -12),Vector2(126,38))')
s=s.replace('draw_string(font,box.position+Vector2(7,16),label,HORIZONTAL_ALIGNMENT_LEFT,132,14,color)','draw_string(font,box.position+Vector2(6,15),label,HORIZONTAL_ALIGNMENT_LEFT,114,13,color)')
s=s.replace('draw_string(font,box.position+Vector2(7,33),str(n.confidence).left(15),HORIZONTAL_ALIGNMENT_LEFT,132,11,Color("a7b7b1"))','draw_string(font,box.position+Vector2(6,31),str(n.confidence).left(13),HORIZONTAL_ALIGNMENT_LEFT,114,10,Color("a7b7b1"))')
s=s.replace('Vector2(15,size.y-16),"自相似分支 = 材料层级','Vector2(15,size.y-16),"真实经历 / 证据源按亲子关系递归展开；虚线是未证推断，不是诊断刻度。')\n return #') if False else s
# Preserve footer code untouched and edit only if target text exists.
p.write_text(s,encoding='utf-8')

# Do not let F6/F7 stubs reset to a blank modal; keep existing production paths.

# Distinct unambiguous initial legal/history graph state for every character.
p=R/'sim.gd';s=p.read_text(encoding='utf-8')
# Add a genuine narrative branch representing a historical feedback hypothesis and an alternative reading.
s=s.replace('var alternatives=add_node.call("coping","替代回应 / 反事实","尚未发生；只用于讨论可能性","非预测，也不改写史实","例如换一个时段、得到替班或由本人决定公开范围；这些条件会改变机会，不保证改变动机。",unknown,0)\n\t\tedges.append',
'''var alternative_context=add_node.call("situation","替代条件 / 尚未发生","玩家尚未安排","未知结果；不是预测","如果窗口、沟通方式、公开权限或空间可达性改变，路径可能不同；这不保证任何人的动机或结果。",context,3)
\tvar alternatives=add_node.call("coping","可选回应分支","未发生的未来可能","反事实；不覆盖当事人历史","可协商、后撤、接受、互助或申诉。这里描述可选行动，不给它们排善恶或诊断等级。",alternative_context,0)
\tvar verified_loop=add_node.call("institution","制度反馈 / 下一段标准","交班条款与已发生的制度状态","来源可查；其影响仍可讨论","已记录规则会改变下一段可用机会；本图只标出制度反馈假说，不将个人归因为病因。",institution,1)
\t\tedges.append({"from":verified_loop,"to":context,"relation":"回到新条件 / 反馈环","state":"制度状态可验证；对个人影响未定"})
\t\tedges.append''')
p.write_text(s,encoding='utf-8')
print('Refined the graph layout to follow authored parent/child evidence nodes; updated dispatch/tutorial gates.')
