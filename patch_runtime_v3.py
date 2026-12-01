from pathlib import Path
R=Path(r'D:\shift-pixel\prototype')

def rep(name,old,new,count=1):
 p=R/name;s=p.read_text(encoding='utf-8')
 if old not in s: print('NOT FOUND',name,repr(old[:60]));return
 if count==1:s=s.replace(old,new,1)
 else:s=s.replace(old,new)
 p.write_text(s,encoding='utf-8')

# Stable dispatch control names and actual user action wiring.
rep('game_shell.gd','   option.name="Policy_"+key','  option.name="Policy_"+key')
rep('game_shell.gd','   var option=_option(spec[1],func(i):_policy_changed(key,values,i))\n  option.name="Policy_"+key','   var option=_option(spec[1],func(i):_policy_changed(key,values,i))\n   option.name="Policy_"+key')
rep('game_shell.gd','   selected_event=events[i]\n   detail.text=_event_text(selected_event)\n   if not ecology.running:guide.accept("inspect_event")','   selected_event=events[i]\n   detail.text=_event_text(selected_event)')
rep('game_shell.gd','   var e=selected_event.duplicate(true)\n   _close_modal()\n   if not ecology.running:_seek_time(float(e.time));time_slider.set_value_no_signal(float(e.time))','   var e=selected_event.duplicate(true)\n   if not ecology.running:guide.accept("inspect_event")\n   _close_modal()\n   if not ecology.running:_seek_time(float(e.time));time_slider.set_value_no_signal(float(e.time))')
# To let the player inspect camera while a clip is paused, allow mouse wheel and pan but keep playhead unchanged.
# Do not advance autonomous roaming during retrospective playback.

# Remove duplicate unfinished entry and always record public actions as reports.
p=R/'ecology_runtime.gd';lines=p.read_text(encoding='utf-8').splitlines();out=[];i=0
while i<len(lines):
 if i+5<len(lines) and lines[i].strip()=='if not a.done:' and '截止时间未完成' in lines[i+2] and lines[i+3].strip()=='if not a.done:':
  i+=3;continue
 out.append(lines[i]);i+=1
s='\n'.join(out)+'\n'
s=s.replace('if e.kind in ["conflict","refusal","queue","relation"]:', 'if e.kind in ["conflict","refusal","queue","relation","encounter","arrive","action","blocked","contact","unfinished"]:')
s=s.replace('if a.wait>1.2:_yield(a)','if a.wait>1.2 and (str(a.id)>blocker or str(actors[blocker].status) not in ["walking","idle_walk"]):_yield(a)')
p.write_text(s,encoding='utf-8')

# Evidence graph: build organic recursive containment from per-person experiences;
# every revealed authored history note remains gated by history_level.
p=R/'sim.gd';s=p.read_text(encoding='utf-8')
start=s.index('func evidence_graph_for(person_id: String) -> Dictionary:')
end=s.index('\nfunc _production(outputs: Dictionary)',start)
new='''func evidence_graph_for(person_id: String) -> Dictionary:
\tvar p=resident(person_id)
\tif p.is_empty():return {"nodes":[],"edges":[]}
\tvar nodes:Array=[]
\tvar edges:Array=[]
\tvar root="root_"+person_id
\tvar counter=0
\tvar add_node=func(kind:String,label:String,source:String,confidence:String,detail:String,parent:String="",branch:int=0):
\t\tvar id="evidence_%s_%d" % [person_id,counter]
\t\tcounter+=1
\t\tnodes.append({"id":id,"kind":kind,"label":label,"source":source,"confidence":confidence,"detail":detail,"parent":parent,"branch":branch})
\t\tif not parent.is_empty():edges.append({"from":parent,"to":id,"relation":"材料层级；不自行证明因果","state":"证据来源可核"})
\t\treturn id
\tvar rootnode={"id":root,"kind":"situation","label":"此刻 / 有限观察","source":"当前可见材料","confidence":"多源且不完整","detail":"从具体现象进入；不代表一个人的全部经历或稳定属性。","parent":"","branch":0}
\tnodes.append(rootnode)
\tvar context=add_node.call("situation","本班条件 / 空间路径","排班与公共现场","有记录，解释开放",str(p.last_action)+"；疲劳估计"+str(p.fatigue)+"；未获供给记录"+str(p.unmet),root,0)
\tvar testimony=add_node.call("self","本人自述","本人表达 / 仅限获准引用","单一视角，不等于唯一真相",str(p.self_note),context,0)
\tvar response=add_node.call("coping","本段可见回应","本人陈述 + 现场观察","观察行动，不读取完整动机",str(p.last_action)+"；"+str(p.coping)+"。相同回应会随条件改变意义。",context,1)
\tfor i in range(mini(int(p.history_level),p.past.size())):
\t\tvar history=add_node.call("history","经历片段 "+str(i+1),"本流程已核查 / 限定来源","有限材料；当事人陈述不能被归零",str(p.past[i]),testimony,0)
\t\tedges.append({"from":history,"to":context,"relation":"可能相关 / 玩家提出的解释","state":"推断，不是因果判定"})
\tvar rels=add_node.call("relation","互助 / 关系网络","关系记录与双方是否回应","关系有方向；不等于共同叙事","可见关系链数："+str(state.known_links.filter(func(k):return str(k).begins_with(person_id+":") or str(k).ends_with(":"+person_id)).size()),response,1)
\tvar institution=add_node.call("institution","制度分类 / 本班标准","命令、签到或机构档案","制度说法可被质疑","本班标准："+(str(state.classification[-1]) if not state.classification.is_empty() else "参与＝同时到岗")+"。这是制度的分类，不是医学/人格结论。",response,2)
\tvar feedback=add_node.call("situation","下一轮条件回环","已留存的规则与交接状态","反馈回路假说，非宿命",str(p.last_action)+"影响可用机会；下一轮也可能有不同回应。",institution,2)
\tedges.append({"from":feedback,"to":context,"relation":"回到新的情境 / 可能循环","state":"可观察反馈，不证明固定人格"})
\tfor e in state.get("scene_events",[]):
\t\tif not e.get("people",[]).has(person_id):continue
\t\tvar eventid=add_node.call("observation","现场："+str(e.kind),str(e.source),"有限行为观察",str(e.text)+"\\n依据："+str(e.basis)+"\\n边界："+str(e.limit),context,1)
\t\tedges.append({"from":eventid,"to":response,"relation":"时序相邻 / 可能有关","state":"关联未证为单因"})
\tvar unknown=add_node.call("unknown","尚未核查 / 其他解释","未获授权材料、缺失记录或互相矛盾的说法","未知；不从图上补全", "未知是一个明确分支，不用诊断或人格刻度填空。",root,3)
\tvar alternatives=add_node.call("coping","替代回应 / 反事实","尚未发生；只用于讨论可能性","非预测，也不改写史实","例如换一个时段、得到替班或由本人决定公开范围；这些条件会改变机会，不保证改变动机。",unknown,0)
\tedges.append({"from":alternatives,"to":context,"relation":"条件不同，结果未定","state":"反事实，不是事实"})
\treturn {"nodes":nodes,"edges":edges,"root":root,"person":person_id,"turn":int(state.turn),"basis":"分支表示材料结构、行动路径和未定解释；不是诊断工具或性格雷达。"}
'''
s=s[:start]+new+s[end:]
p.write_text(s,encoding='utf-8')
print('Applied route controls, gated event guide, deduplicated reports, and rewritten graph.')
