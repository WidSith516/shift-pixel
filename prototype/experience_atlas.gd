extends RefCounted
# Narrative evidence hierarchy. Containment is not causation; every material
# has a speaker/source and a limit. No hidden motive values or diagnostic axes.
var nodes: Array=[]
var edges: Array=[]
var serial: int=0
var prefix: String=""
func _node(kind:String,label:String,source:String,confidence:String,detail:String,parent:String="") -> String:
 var id=prefix+"_"+str(serial)
 serial+=1
 nodes.append({"id":id,"kind":kind,"label":label,"source":source,"confidence":confidence,"detail":detail,"parent":parent})
 return id
func build(state:Dictionary,person_id:String) -> Dictionary:
 nodes=[];edges=[];serial=0;prefix=person_id
 var p:Dictionary={}
 for person in state.get("residents",[]):
  if str(person.id)==person_id:p=person
 if p.is_empty():return {"nodes":[],"edges":[],"root":""}
 var root=_node("root",str(p.name)+" / 此刻","本流程可见材料","有限 / 多源","这是一张可展开的经验与精神图谱，不是疾病测量、人格属性或完整读心。分支表达材料层级，关联线只提出有来源的解释。")
 var history=_node("group","记忆 / 自我叙述","已公开的自述与已核查片段","仍有未取得材料","曾经经历怎样进入当下，是需要被讨论的关系；经历不把人固定为一种反应。",root)
 var self_text := str(p.get("self_note", ""))
 if self_text == "":
  var initial_notes: Array = state.get("profile_notes", {}).get(person_id, [])
  self_text = str(initial_notes[0]) if not initial_notes.is_empty() else "尚无本人原话；不能替本人补写解释。"
 var self_node=_node("self","本人自述","本人入班表达","当事人视角",self_text,history)
 var notes:Array=state.get("profile_notes",{}).get(person_id,[])
 for i in range(1,notes.size()):
  var episode=_node("history","已揭露经历 "+str(i),"本流程限定核查 / 见原证词","有限材料，不是全传",str(notes[i]),self_node)
  edges.append({"from":episode,"to":self_node,"relation":"由本人材料回看当下；关联有待解释","state":"可能相关，不是病因判定"})
 if int(p.get("history_level",0))<p.get("past",[]).size():
  _node("unknown","未取得的经历","未核查或未获授权","未知 / 不推测","这里不展示未解锁的经历内容。未知不是空白人格，也不应被诊断标签填满。",history)
 var context=_node("group","情境 / 实际机会","排班、窗口和可见环境","条件有记录；作用需讨论","窗口、劳动安排、空间可达性和公开范围一起塑造可用机会。",root)
 var last_board:Dictionary=state.get("last_board",{})
 var assignment:Dictionary=last_board.get("assignments",{}).get(person_id,{})
 _node("situation","被安排的条件","玩家安排 / 本段任务书","安排不等于接受", "任务："+str(assignment.get("task","尚未下达"))+"；传达："+str(assignment.get("approach","尚未沟通"))+"；窗口："+str(last_board.get("route","尚未执行"))+"；材料用途："+str(last_board.get("records","未核查")),context)
 var observed=_node("observation","现场行为片段","公共区域观察","动作可见 / 私下内容未知","展开以查看本段发生在此人身上的具体事件。",context)
 var seen=0
 for event in state.get("scene_events",[]):
  if not event.get("people",[]).has(person_id):continue
  var period_label := "第 %d 段" % int(event.get("turn", 0)) if event.has("turn") else "%.1fs" % float(event.get("time", 0.0))
  var label={"arrive":"到达对象","action":"活动完成","queue":"等待对象","encounter":"通道相遇","unfinished":"未完成活动","refusal":"留下异议","relation":"互助与联系","conflict":"配给争取","contact":"公共接触","blocked":"路径不可达"}.get(str(event.kind),"现场记录")
  var detail=str(event.text)+"\n\n时段："+period_label+"\n依据："+str(event.basis)+"\n限制："+str(event.limit)
  var eid=_node("observation",str(label)+" · "+period_label,str(event.source),"有限现场证据",detail,observed)
  nodes[-1]["event_time"]=float(event.time)
  seen+=1
 if seen==0:_node("unknown","尚无现场过程","本段尚未执行","没有观察记录","开始时段后才出现行动材料；图谱不会提前透露角色决定。",observed)
 var response=_node("group","回应 / 关系回响","现场与本人证词","回应可变，非人格刻度","同一应对在不同条件下会有不同保护作用和代价。",root)
 var action=_node("coping","可见回应","本人表达与已记录行动","不读取完整动机",str(p.get("last_action","尚无记录"))+"\n\n入班自述中的应对语汇："+str(p.get("coping","未知"))+"\n这些语汇不是诊断；也不保证下一段重复。",response)
 var links=[]
 for key in state.get("known_links",[]):
  var pair=str(key).split(":")
  if pair.size()!=2 or (pair[0]!=person_id and pair[1]!=person_id):continue
  var names=[]
  for id in pair:
   for q in state.residents:
    if q.id==id:names.append(str(q.name))
  if names.size()==2:links.append(names[0]+" → "+names[1])
 _node("relation","他人与非正式联系","已知有向关系 / 便条","一方联系不等于双方同意", "已知联系："+("；".join(links) if not links.is_empty() else "尚未记录")+"。是否共同承担、是否同意转交，仍需各自证词。",action)
 var system=_node("group","制度 / 可能回环","上级命令与后续机会","制度来源可质疑","机构如何记录一次回应，会改变下一段的条件；不是对人的最终定义。",root)
 var standard="参与＝同时到岗"
 if not state.get("classification",[]).is_empty():standard=str(state.classification[-1])
 var institution=_node("institution","机构如何命名","交班标准 / 机构来源","分类不是医学结论",standard+"。记录与实际接受、实际领取可能不同；玩家应对照本人和现场材料。",system)
 var loop=_node("situation","条件可能再次强化","制度反馈假说","不是确定因果", "任务/权限影响行动机会，制度又按可见结果修订条件。这个回环可以被新的窗口、替班、授权或本人选择打断。",institution)
 edges.append({"from":loop,"to":context,"relation":"规则 → 新机会 → 新回应；反馈假说","state":"可能回环，不是个人宿命"})
 edges.append({"from":action,"to":institution,"relation":"被机构记录 / 分类","state":"对照机构证词，不合并为真相"})
 var alternative=_node("unknown","另一种解释 / 未发生","尚未发生的条件与缺失材料","未知 / 反事实","换一个窗口、得到替班、由本人决定公开范围，可能改变可用机会，但不保证某种行为。反事实不会改写已发生的经历。",system)
 edges.append({"from":alternative,"to":context,"relation":"条件不同，回应未定","state":"反事实，不是已发生事实"})
 return {"nodes":nodes.duplicate(true),"edges":edges.duplicate(true),"root":root,"person":person_id,"turn":int(state.turn)}
