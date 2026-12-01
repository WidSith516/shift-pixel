extends RefCounted
# Fixed-step authoritative spatial executor. Accounting is committed only once
# all movement/work time has elapsed. Historical frames are data, never actors.
signal observed(event: Dictionary)
signal completed(result: Dictionary)
const LAYOUT=preload("res://habitat_layout.gd")
const OBS=preload("res://npc_observation.gd")
const FIELD=preload("res://field_search.gd")
const WALK_SPEED_M_PER_SECOND := 1.65
const SEARCH_SECONDS_PER_HOUR := 2.25
var layout=LAYOUT.new()
## 实时互相观察：NPC 看见彼此的行为 → 形成认知 → 反过来影响自己的选择（确定性）
var observation_state: Dictionary = OBS.init_state()
var last_observed_tick: int = -1

## 游戏侧接入 PCG 建筑：换掉固定 6 区平面图（接口与 habitat_layout 兼容）
func attach_layout(h) -> void:
 layout=h
var actors: Dictionary={}
var events: Array=[]
var tracks: Dictionary={}
var frames: Array=[]
var elapsed=0.0
var duration=32.0
var running=false
var paused=false
var speed=1.0
var board: Dictionary={}
var sim
var rng=RandomNumberGenerator.new()
var accumulator=0.0
var frame_accumulator=0.0
var contacts: Dictionary={}
var total_moved=0.0
var idle_goals: Dictionary={}
var idle_clock=0.0
var active_path_revision := 0
var replan_events: Array = []
var last_environment_event_revision := -1

func setup(world_sim) -> void:
 sim=world_sim
 actors.clear()
 idle_goals.clear()
 running=false
 paused=false
 accumulator=0.0
 for i in range(sim.state.residents.size()):
  var p: Dictionary=sim.state.residents[i]
  var raw=sim.state.get("actor_positions",{}).get(p.id,[])
  var pos=layout.nearest(Vector2(float(raw[0]),float(raw[1]))) if raw is Array and raw.size()==2 else layout.start_position(i)
  if not layout.walkable(pos):
   pos=layout.nearest(pos)
  actors[p.id]={"id":p.id,"position":pos,"status":"idle","label":"自主活动","action":"","station":"","path":PackedVector2Array(),"cursor":0,"wait":0.0,"work":0.0,"done":false,"distance":0.0,"witnessed":false}

func _path_is_walkable(path: PackedVector2Array) -> bool:
 if path.is_empty():
  return false
 for point in path:
  if not layout.walkable(point):
   return false
 return true

func begin(plan: Dictionary) -> Array:
 var errors: Array=sim.validate_board(plan)
 if running: errors.append("已有行动时段运行中。")
 if not errors.is_empty():return errors
 board=plan.duplicate(true)
 var native_records: Array = sim.state.get("native_decisions", [])
 var checked_native: Dictionary = {}
 for i in range(native_records.size()-1,-1,-1):
  var record: Dictionary = native_records[i]
  if int(record.get("turn",-1)) != int(sim.state.turn):continue
  var pid:=str(record.get("resident_id",""))
  if checked_native.has(pid):continue
  checked_native[pid]=true
  if str(record.get("plan","")) != JSON.stringify(board) or int(record.get("environment_revision",-1)) != int(sim.state.get("environment_revision",0)):
   if str(sim.decision_overrides.get(pid,"")) == str(record.get("action_id","")):sim.decision_overrides.erase(pid)
 active_path_revision=int(sim.state.get("environment_revision",0))
 replan_events=[]
 elapsed=0.0
 accumulator=0.0
 total_moved=0.0
 events=[]
 tracks={}
 frames=[]
 contacts={}
 frame_accumulator=0.0
 paused=false
 running=true
 idle_goals.clear()
 # Expired isolation is released by the accounting layer; do not silently renew.
 rng.seed=int(sim.state.seed)
 rng.state=int(sim.state.rng_state)
 var slots={}
 for p in sim.state.residents:
  var a: Dictionary=actors[p.id]
  var assignment: Dictionary=sim.effective_assignment(str(p.id), board)
  var action="assigned"
  if str(board.get("isolate",""))==p.id:
   action="isolated"
  else:
   var best=-100000.0
   var legal_actions: Array = []
   for candidate in sim.decision_candidates(p.id,assignment,board):
    if not bool(candidate.get("legal", false)):
     continue
    legal_actions.append(str(candidate.get("id", "")))
    var weight=float(candidate.get("score", 0.0))+rng.randf_range(-0.02,0.02)
    if weight>best:
     best=weight
     action=str(candidate.get("id", "refuse"))
   if best < -0.5:
    action="refuse"
   var override=str(sim.decision_overrides.get(p.id,""))
   if legal_actions.has(override):action=override
  var station_key=str(assignment.task)
  match action:
   "rest":station_key="rest"
   "aid":station_key="care" if int(sim.resident(sim._closest(p.id)).get("fatigue",0))>55 else "social"
   "claim":station_key="ration"
   "refuse":station_key="appeal"
   "isolated":station_key="isolation"
  var index=int(slots.get(station_key,0))
  slots[station_key]=index+1
  var survey: Dictionary = {}
  if action == "assigned" and station_key == "survey":
   survey = FIELD.route(layout, sim.field_search_spec(board), a.position)
  var target: Vector2 = survey.get("target", Vector2.ZERO) if station_key == "survey" else layout.station(station_key)
  var path: PackedVector2Array
  if station_key == "survey":
   path = survey.get("outbound", PackedVector2Array())
  else:
   target=layout.nearest(target+Vector2(float(index%2)*.5,float(int(index/2))*.42))
   path=layout.path(a.position,target)
  if not _path_is_walkable(path):
   path=PackedVector2Array()
  a.merge({"action":action,"station":station_key,"target":target,"path":path,"cursor":0,"status":"walking","label":"","wait":0.0,"work":0.0,"done":false,"distance":0.0,"witnessed":false,"post_path":PackedVector2Array(),"post_cursor":0,"post_pause":0.0,
   "field_phase":"outbound" if station_key == "survey" else "", "path_hash":_path_hash(path), "replan_reason":"initial_plan", "field_reason":str(survey.get("reason", "")), "field_drop":survey.get("drop", Vector2.INF)},true)
  a.label="前往"+_station_name(a)
  tracks[p.id]={"start":[a.position.x,a.position.y],"points":[[a.position.x,a.position.y]],"station":station_key,"planned_task":assignment.task,"action":action,"started_work_at":-1.0,"finished_at":-1.0}
  if path.is_empty():
   a.status="blocked"
   a.label=FIELD.receipt_text(a.field_reason) if station_key == "survey" and a.field_reason != "" else "目标不可达 / 未完成"
   _event("blocked",[p.id],p.name+"："+a.label+"，本段不能虚记产出。",station_key)
  elif path.size()==1 and a.position.distance_to(target) <= 0.05:
   a.status="queue"
   a.label="等待使用对象"
 _event("start",[],"时段开始。先观察位置和行动，再对照当事人解释；没有自动公开私下内容。","")
 _record_frame()
 return []

func advance(delta: float) -> void:
 if not running or paused:return
 accumulator+=minf(delta,.25)*speed
 while accumulator>=.05 and running:
  _step(.05)
  accumulator-=.05

func _latest_environment_event(revision: int) -> Dictionary:
 var events: Array=sim.environment_events() if sim!=null and sim.has_method("environment_events") else []
 for i in range(events.size()-1,-1,-1):
  var event: Dictionary=events[i]
  if int(event.get("revision",-1))==revision:return event
 return {}

func _replan_for_environment_change(revision: int) -> void:
 var summary: Dictionary = sim.environment_public_summary()
 var environment_event: Dictionary = _latest_environment_event(revision)
 var cause_kind := str(environment_event.get("kind", "access_changed"))
 var affected_facility := str(environment_event.get("facility_id", ""))
 var affected_room := str(environment_event.get("room_id", ""))
 active_path_revision=revision
 for id in actors:
  var a: Dictionary=actors[id]
  if a.done or str(a.status) in ["idle","done"]:continue
  var needs_replan := str(a.status) == "blocked"
  if cause_kind=="facility_fault":
   needs_replan = needs_replan or str(a.station)==affected_facility
  elif cause_kind=="facility_fault_resolved":
   needs_replan = str(a.station)==affected_facility or str(a.status)=="blocked"
  elif not needs_replan and layout.has_method("room_at") and layout.has_method("is_room_locked"):
   var target_room: String = str(layout.room_at(a.get("target", a.position)).get("id", ""))
   needs_replan = layout.is_room_locked(target_room)
   var existing: PackedVector2Array = a.get("path", PackedVector2Array())
   for i in range(int(a.get("cursor", 0)), existing.size()):
    var room_id: String = str(layout.room_at(existing[i]).get("id", ""))
    if layout.is_room_locked(room_id):needs_replan=true;break
  if not needs_replan:continue
  var assignment: Dictionary=sim.effective_assignment(str(id),board)
  var old_hash:=str(a.get("path_hash",_path_hash(a.get("path",PackedVector2Array()))))
  var old_target: Vector2=a.get("target",a.position)
  var old_station := str(a.station)
  var candidates: Array=_targets_for_actor(str(a.station),a)
  var selected: Dictionary=_best_reachable_target(a,candidates)
  var reason: String="access_changed"
  if cause_kind=="facility_fault":reason="facility_fault"
  elif cause_kind=="facility_fault_resolved":reason="facility_restored"
  if selected.is_empty() and str(a.station)=="survey":
   a.status="blocked";a.field_reason="no_return" if str(a.field_phase)=="returning" else "room_locked"
   a.label=FIELD.receipt_text(str(a.field_reason));a.replan_reason=reason;a.path_hash=""
   _log_replan(str(id),reason,old_hash,"",old_target,old_target,"blocked")
   continue
  if selected.is_empty():
   var response:=_replan_action_from_rules(str(id),assignment)
   if response.is_empty():
    a.status="blocked";a.label="环境变化 · 没有合法替代路线"
    a.replan_reason=reason;a.path_hash=""
    _log_replan(str(id),reason,old_hash,"",old_target,old_target,"blocked")
    continue
   a.action=str(response.id)
   a.station=_station_for_action(str(response.id),str(id),assignment)
   candidates=_targets_for_actor(str(a.station),a)
   selected=_best_reachable_target(a,candidates)
   sim.decision_overrides[str(id)]=str(response.id)
   reason="npc_reselected_after_"+reason
  if selected.is_empty():
   a.status="blocked";a.label="环境变化 · 没有合法替代路线"
   a.replan_reason=reason;a.path_hash=""
   _log_replan(str(id),reason,old_hash,"",old_target,old_target,"blocked")
   continue
  var target: Vector2=selected.position
  var path: PackedVector2Array=layout.path(a.position,target)
  if not _path_is_walkable(path):
   a.status="blocked";a.label="环境变化 · 路径不可达"
   a.replan_reason="path_invalid_after_"+reason;a.path_hash=""
   _log_replan(str(id),str(a.replan_reason),old_hash,"",old_target,target,"blocked")
   continue
  if old_station != str(a.station) or old_target.distance_to(target)>0.1:a.work=0.0
  if str(a.station)=="survey":a.field_reason=""
  a.target=target;a.path=path;a.cursor=0;a.status="walking";a.wait=0.0
  a.station=str(a.station);a.replan_reason=reason;a.path_hash=_path_hash(path)
  if str(a.get("field_phase",""))=="returning":
   a.field_drop=target;a.label="环境变化 · 重新规划送交路线"
  else:
   a.label="环境变化 · 重新规划前往"+_station_name(a)
  _log_replan(str(id),reason,old_hash,str(a.path_hash),old_target,target,"replanned")

func _targets_for_actor(station_key: String, actor: Dictionary) -> Array:
 if sim!=null and sim.has_method("station_available") and not sim.station_available(station_key):
  return []
 if station_key=="survey":
  var phase:=str(actor.get("field_phase","outbound"))
  if phase=="returning":
   var spec: Dictionary=sim.field_search_spec(board)
   if spec.is_empty() or not layout.has_method("content_target"):return []
   if layout.is_room_locked(str(spec.receiving.id)):return []
   var drop: Vector2=layout.content_target(str(spec.receiving.id),spec.receiving.position)
   return [{"room_id":str(spec.receiving.id),"position":drop,"floor":int(spec.receiving.floor)}] if drop.is_finite() else []
  var route: Dictionary=FIELD.route(layout,sim.field_search_spec(board),actor.position)
  return [{"room_id":str(sim.field_search_spec(board).get("room",{}).get("id","")),"position":route.target,"floor":int(sim.field_search_spec(board).get("room",{}).get("floor",1))}] if route.get("reason","")=="" else []
 if layout.has_method("station_candidates"):
  return layout.station_candidates(station_key)
 var target: Vector2=layout.station(station_key)
 var room_id := str(layout.room_at(target).get("id","")) if layout.has_method("room_at") else ""
 return [{"room_id":room_id,"position":target,"floor":1}] if target.is_finite() else []

func _best_reachable_target(actor: Dictionary, candidates: Array) -> Dictionary:
 var best: Dictionary={}
 var best_cost:=INF
 for candidate in candidates:
  var target: Vector2=candidate.get("position",Vector2.INF)
  if not target.is_finite():continue
  var path: PackedVector2Array=layout.path(actor.position,target)
  if not _path_is_walkable(path):continue
  var cost:=_path_distance(path)
  if cost<best_cost:best_cost=cost;best=candidate.duplicate(true);best["path"]=path
 return best

func _replan_action_from_rules(person_id: String, assignment: Dictionary) -> Dictionary:
 var actions: Array=sim.decision_candidates(person_id,assignment,board)
 var eligible: Array=[]
 for candidate in actions:
  if not bool(candidate.get("legal",false)) or str(candidate.get("id",""))=="assigned":continue
  eligible.append(candidate)
 eligible.sort_custom(func(a,b):return float(a.score)>float(b.score))
 return eligible[0] if not eligible.is_empty() else {}

func _station_for_action(action: String, person_id: String, assignment: Dictionary) -> String:
 match action:
  "rest":return "rest"
  "aid":return "care" if int(sim.resident(sim._closest(person_id)).get("fatigue",0))>55 else "social"
  "claim":return "ration"
  "refuse":return "appeal"
 return str(assignment.get("task","rest"))

func _path_distance(path: PackedVector2Array) -> float:
 var total:=0.0
 for i in range(1,path.size()):total+=path[i-1].distance_to(path[i])
 return total

func _path_hash(path: PackedVector2Array) -> String:
 var points: Array=[]
 for p in path:points.append("%.2f,%.2f" % [p.x,p.y])
 return str(hash("|".join(points)))

func _log_replan(person_id: String, reason: String, old_hash: String, new_hash: String, old_target: Vector2, new_target: Vector2, status: String) -> void:
 var record: Dictionary={"resident_id":person_id,"reason":reason,"old_path_hash":old_hash,"new_path_hash":new_hash,
  "old_target":[old_target.x,old_target.y],"new_target":[new_target.x,new_target.y],"status":status,
  "revision":active_path_revision,"turn":int(sim.state.get("turn",0))}
 replan_events.append(record)
 sim.state["replan_events"] = replan_events.duplicate(true)
 _event("replan",[person_id],sim.resident(person_id).name+"因环境变化重新核对通路。",str(actors[person_id].get("station","")))
 if sim.has_method("record_public_goal_update"):
   var public_goal := "环境变化后确认可达路线" if status=="replanned" else "环境变化后暂无合法路线"
   sim.record_public_goal_update(person_id,public_goal,reason)

func _step(dt: float) -> void:
 if sim != null:
  var revision := int(sim.state.get("environment_revision",0))
  if revision != active_path_revision:
   var environment_event: Dictionary = _latest_environment_event(revision)
   if not environment_event.is_empty() and int(environment_event.get("revision",-1)) != last_environment_event_revision:
    last_environment_event_revision=revision
    var kind:=str(environment_event.get("kind","environment_changed"))
    var facility:=str(environment_event.get("facility_id",environment_event.get("room_id","设施")))
    var event_text: String="设施「%s」发生故障；受影响行动将重新核对合法路线。" % facility if kind=="facility_fault" else ("设施「%s」已恢复；受影响行动重新核对可达路线。" % facility if kind=="facility_fault_resolved" else "环境通路发生变化；行动将重新核对合法路线。")
    _event(kind,[],event_text,facility)
   _replan_for_environment_change(revision)
 elapsed+=dt
 # 实时观察：每 0.5 秒全场互看一次，写入认知（确定性：id 排序 + 哈希抽签）
 var obs_tick:=int(elapsed*2.0)
 if obs_tick!=last_observed_tick and actors.size()>1:
  last_observed_tick=obs_tick
  var snap: Dictionary={}
  var rooms: Dictionary={}
  for oid in actors:
   var oa: Dictionary=actors[oid]
   var oact:=str(oa.get("action",""))
   if oact=="":
    oact=_activity_action(oa)
   snap[oid]={"position":oa.position,"action":oact,"label":str(oa.label),"status":str(oa.status)}
   rooms[oid]=_room_of_position(oa.position)
  observation_state=OBS.observe_tick(observation_state,snap,rooms,obs_tick)
 for id in actors:
  var a: Dictionary=actors[id]
  if a.done:
   if a.station != "survey":_post_activity(a,dt)
   continue
  match str(a.status):
   "walking":_walk(a,dt)
   "queue":_acquire(a,dt)
   "working":
    a.work+=dt
    if a.work>=_required_work(a):
     if a.station == "survey":
      _start_field_return(a)
      continue
     a.done=true
     a.status="done"
     a.label=_activity_label(a)+" · 完成"
     tracks[id].finished_at=elapsed
     _event("action",[id],sim.resident(id).name+"在"+_station_name(a)+"完成了可见活动。",a.station)
     _prepare_post_path(a)
 frame_accumulator+=dt
 if frame_accumulator>=.25:
  frame_accumulator=0.0
  _record_frame()
 if elapsed>=duration:finish()

func _walk(a: Dictionary,dt: float) -> void:
 var path: PackedVector2Array=a.path
 if int(a.cursor)>=path.size():
  if a.get("field_phase", "") == "returning":
   a.status="done"
   a.label="已到储物间 · 等待段末入库"
   a.done=true
   a.field_phase="delivered"
   tracks[a.id].finished_at=elapsed
   _event("field_arrival",[a.id],sim.resident(a.id).name+"已到收货点，物资将在段末清点。",a.station)
   return
  a.status="queue"
  a.label="等待"+_station_name(a)
  return
 var goal: Vector2=path[int(a.cursor)]
 if a.position.distance_to(goal)<.025:
  a.cursor+=1
  return
 var moved_step: float = WALK_SPEED_M_PER_SECOND*dt
 var next: Vector2=a.position.move_toward(goal,moved_step)
 var blocker=_blocking(a.id,a.position,next)
 if not blocker.is_empty():
  a.wait+=dt
  var other_name=str(sim.resident(blocker).name)
  # ① 借过：对方停着，而且贴过去不会撞上 → 直接过，别在原地耗
  if _may_borrow(str(a.id),blocker,next):
   a.position=next
   a.distance+=moved_step
   total_moved+=moved_step
   a.label="借过 "+other_name
   a.wait=maxf(0.0,a.wait-dt*0.5)
   return
  # ② 低优先级的一方主动绕；高优先级原地等对方让开
  var mine=_pass_priority(str(a.id),str(a.status))
  var theirs=_pass_priority(blocker,str(actors[blocker].status))
  var i_yield = mine[0]>theirs[0] or (mine[0]==theirs[0] and str(mine[1])>str(theirs[1]))
  a.label=("让路 / 等候" if not i_yield else "绕路")+other_name
  var key=str(a.id)+":"+blocker
  if a.wait>.8 and not contacts.has(key):
   contacts[key]=true
   _event("encounter",[a.id,blocker],sim.resident(a.id).name+"在通道前等候"+other_name+"，等待占用了本段工时。",a.station)
  # ③ 只要低优先级，立刻开始找路；不再等 1.2 秒（那就是卡死的来源）
  if i_yield:
   _yield(a)
  # ④ 看门狗：等太久说明绕不出去，强制重排一次并记账，避免无声卡死
  if a.wait>2.5:
   a.wait=0.0
   var repaired=_force_repath(a)
   if not repaired:
    a.status="blocked"
    a.label="被堵住"
    _event("blocked",[a.id],"通道拥堵，"+sim.resident(a.id).name+"本段无法继续。",a.station)
  return
 var moved=a.position.distance_to(next)
 a.position=next
 a.distance+=moved
 total_moved+=moved
 a.wait=0.0
 a.label="送往储物间" if a.get("field_phase", "") == "returning" else "前往"+_station_name(a)
 var points: Array=tracks[a.id].points
 if Vector2(float(points[-1][0]),float(points[-1][1])).distance_to(next)>.3:points.append([next.x,next.y])

## 占位判定：除了身体贴近，还带上"认知偏置"——
## 目击者对某人印象差就主动拉开距离（回避半径更大），印象好则允许贴得更近。
func _blocking(id: String,from: Vector2,to: Vector2) -> String:
 var bias: Dictionary=OBS.decision_bias(observation_state,id)
 for other in actors:
  if other==id:continue
  var pos: Vector2=actors[other].position
  var avoid:=float(bias.get(str(other),0.0))
  var radius:=.31+maxf(0.0,-avoid)*.34
  if to.distance_to(pos)<radius and to.distance_to(pos)<from.distance_to(pos)-.001:return other
 return ""

## 位置 → 房间（供观察层判定"同屋/相邻"）
func _room_of_position(p: Vector2) -> String:
 if layout==null:return ""
 for rv in layout.rooms_virtual:
  if (rv as Dictionary).get("rect_v",Rect2()).has_point(p):
   return str((rv as Dictionary).get("id",""))
 return ""

## 当前行为的语义标签（喂给观察层，供他人形成认知）
func _activity_action(a: Dictionary) -> String:
 match str(a.get("status","")):
  "walking":return "walk"
  "queue":return "wait"
  "working":return "work_fast" if float(a.get("work",0.0))>0.6 else "work_slow"
  "done":return "give_object" if str(a.get("station","")) in ["ration","water","care"] else "work_fast"
  _:return "silent"


## 通行优先级：正在行走的高于停着的（停着的人本来就该让路），同状态比 id。
## 关键作用：让相遇的两人里**恰好一个**是低优先级，否则两边都等 → 死锁。
func _pass_priority(id: String, status: String) -> Array:
 var moving := 0 if status in ["walking", "idle_walk"] else 1
 return [moving, id]


## 借过：对方不是在走（站着/排队/干活），且不会撞进对方身体，就可以贴着过。
## 硬碰撞半径比 _blocking 的社交半径小得多，窄通道才有得走。
func _may_borrow(my_id: String, blocker_id: String, to: Vector2,
  hard_radius: float = 0.155) -> bool:
 if not actors.has(blocker_id):
  return true
 var st := str((actors[blocker_id] as Dictionary).get("status", ""))
 if st in ["walking", "idle_walk"]:
  return false
 var pos: Vector2 = (actors[blocker_id] as Dictionary).position
 return to.distance_to(pos) >= hard_radius


## 绕路候选：等得越久，探得越远、越允许侧向；前几档是"借位"，后面才是"绕远"。
func _detour_offsets(wait: float) -> Array:
 var base := [Vector2(0.5, 0), Vector2(-0.5, 0), Vector2(0, 0.5), Vector2(0, -0.5)]
 var wide := [Vector2(0.5, 0.5), Vector2(-0.5, 0.5), Vector2(0.5, -0.5),
  Vector2(-0.5, -0.5), Vector2(1.0, 0), Vector2(-1.0, 0), Vector2(0, 1.0),
  Vector2(0, -1.0)]
 var out: Array = []
 out.append_array(base)
 if wait > 0.35:
  out.append_array(wide)
 if wait > 1.2:
  # 再退一步：允许先离开目标方向，换一侧重排
  out.append_array([Vector2(1.4, 0.8), Vector2(-1.4, 0.8),
   Vector2(1.4, -0.8), Vector2(-1.4, -0.8)])
 return out


## 兜底重排：朝目标方向找一个可达、且不被立刻堵死的位置，重新规划；
## 实在找不到就返回 false，交给调用方记一次 blocked（不静默卡死）。
func _force_repath(a: Dictionary) -> bool:
 if layout==null or str(a.get("target",""))=="":
  return false
 var target: Vector2 = a.target
 var best := Vector2.ZERO
 var found := false
 var best_d := 1.0e18
 for step in [0.6, 1.0, 1.5, 2.2]:
  for dir in [Vector2(1,0), Vector2(-1,0), Vector2(0,1), Vector2(0,-1),
    Vector2(0.7,0.7), Vector2(-0.7,0.7), Vector2(0.7,-0.7), Vector2(-0.7,-0.7)]:
   var cand: Vector2 = layout.nearest(a.position + dir * step)
   var d: float = cand.distance_to(target)
   if d < best_d and cand != a.position:
    best_d = d
    best = cand
    found = true
  if found:
   break
 if not found:
  return false
 var p: PackedVector2Array = layout.path(a.position,best)
 if p.size()<2:
  return false
 var tail: PackedVector2Array = layout.path(best,target)
 if tail.is_empty():
  return false
 p.append_array(tail)
 a.path=p
 a.cursor=0
 return true

func _yield(a: Dictionary) -> void:
 # Bounded local grid detours; no crossing walls to escape a crowd.
 var wait_now := float(a.get("wait",0.0))
 for offset in _detour_offsets(wait_now):
  var proposed: Vector2=layout.nearest(a.position+offset)
  var reach := 0.76 + (0.6 if wait_now>0.35 else 0.0) + (0.8 if wait_now>1.2 else 0.0)
  if proposed.distance_to(a.position)>reach or proposed.distance_to(a.position)<0.25:continue
  # 耐心越久，越愿意贴着别人换位置
  var crowd := 0.4 - (0.14 if wait_now>0.35 else 0.0) - (0.10 if wait_now>1.2 else 0.0)
  var safe=true
  for id in actors:
   if id!=a.id and proposed.distance_to(actors[id].position)<crowd:safe=false
  var detour=layout.path(a.position,proposed)
  if not safe or detour.size()<2 or detour.size()>6:continue
  var tail=layout.path(proposed,a.target)
  if tail.is_empty():continue
  detour.append_array(tail)
  a.path=detour
  a.cursor=0
  a.wait=0.0
  return

func _station_name(a: Dictionary) -> String:
 return "补给搜查点" if a.station == "survey" else str(LAYOUT.STATIONS[a.station].name)

func _start_field_return(a: Dictionary) -> void:
 var spec: Dictionary = sim.field_search_spec(board)
 a.field_phase="returning"
 a.target=a.field_drop
 if spec.is_empty() or layout.is_room_locked(str(spec.room.id)) or layout.is_room_locked(str(spec.receiving.id)):
  a.path=PackedVector2Array()
  a.field_reason="room_locked"
 else:
  a.path=layout.path(a.position,a.target)
  if not _path_is_walkable(a.path):a.field_reason="no_return"
 if a.field_reason != "":
  a.status="blocked"
  a.label=FIELD.receipt_text(a.field_reason)
  _event("blocked",[a.id],a.label,a.station)
  return
 a.cursor=0
 a.wait=0.0
 a.status="walking"
 a.label="已查找 · 送往储物间"
 _event("field_return",[a.id],sim.resident(a.id).name+"已完成查找，正送往储物间。尚未入库。",a.station)

func _acquire(a: Dictionary,dt: float) -> void:
 var busy=0
 var owner=""
 for id in actors:
  var b: Dictionary=actors[id]
  if id!=a.id and b.station==a.station and b.status=="working":
   busy+=1
   owner=id
 var capacity := 1 if a.station == "survey" else int(LAYOUT.STATIONS[a.station].capacity)
 if busy>=capacity:
  a.wait+=dt
  a.label="排队 · "+_station_name(a)
  if a.wait>.7 and not a.witnessed:
   a.witnessed=true
   _event("queue",[a.id,owner],sim.resident(a.id).name+"与"+sim.resident(owner).name+"使用同一对象；前者正在排队，原任务尚未完成。",a.station)
  return
 a.status="working"
 a.label=_activity_label(a)
 a.work=0.0
 tracks[a.id].started_work_at=elapsed
 _event("arrive",[a.id],sim.resident(a.id).name+"抵达"+_station_name(a)+"，开始"+a.label+"。",a.station)
 if a.action=="aid":_event("relation",[a.id,sim._closest(a.id)],sim.resident(a.id).name+"转向非正式照料或联系，原岗位没有同时被完成。",a.station)
 elif a.action=="claim":_event("conflict",[a.id],sim.resident(a.id).name+"没有前往原岗位，转而在配给对象旁优先争取份额。",a.station)
 elif a.action=="refuse":_event("refusal",[a.id],sim.resident(a.id).name+"在异议点留下申诉，没有执行原安排；原因仍需核对本人说法。",a.station)

func _activity_label(a: Dictionary) -> String:
 if a.station=="survey":return "现场搜查 / 占用工时"
 if a.action=="rest" or (a.action=="assigned" and a.station=="rest"):return "休息 / 保留自主时间"
 if a.action=="aid":return "照料 / 转交便条"
 if a.action=="claim":return "优先取用 / 绕过程序"
 if a.action=="refuse":return "拒绝并申诉"
 if a.action=="isolated":return "等待限期复核"
 return {"ration":"整理托盘 / 发放配给","water":"检查净水压力","maintenance":"检修设备 / 更换零件","archive":"核查原件 / 记录访谈","care":"协调替班与照料","liaison":"通讯 / 外部协商"}.get(a.station,"自主活动")
func _required_work(a: Dictionary) -> float:
 if a.station=="survey":
  var spec: Dictionary = sim.field_search_spec(board)
  return SEARCH_SECONDS_PER_HOUR * float(spec.get("container", {}).get("search_hours", 2))
 if a.action in ["refuse","claim"]:return 2.8
 if a.action=="isolated":return 4.0
 return 4.5 if a.action=="assigned" else 3.8

func _prepare_post_path(a: Dictionary) -> void:
 if a.action=="isolated":return
 var choices: Array=layout.safe_points(maxi(0,layout.zone_at(a.position)))
 if choices.is_empty():return
 var best: Vector2=a.position
 for goal in choices:
  if goal.distance_to(a.position)<.7:continue
  if not _blocking(a.id,a.position,goal).is_empty():continue
  best=goal
  break
 a.post_path=layout.path(a.position,best)
 a.post_cursor=0
 a.post_pause=1.5

func _post_activity(a: Dictionary,dt: float) -> void:
 if a.action=="isolated":return
 if float(a.post_pause)>0:
  a.post_pause-=dt
  return
 var path: PackedVector2Array=a.post_path
 if int(a.post_cursor)<path.size():
  var goal: Vector2=path[int(a.post_cursor)]
  if a.position.distance_to(goal)<.025:
   a.post_cursor+=1
   return
  var next: Vector2=a.position.move_toward(goal,.8*dt)
  if not _blocking(a.id,a.position,next).is_empty():return
  a.position=next
  a.status="idle_walk"
  a.label="任务后自主走动 / 不重复计产出"
 else:
  a.status="done"
  a.label="已完成 / 收尾与短暂停留"
  for other in actors:
   if other==a.id:continue
   var key="contact_"+str(a.id)+":"+str(other)
   if a.position.distance_to(actors[other].position)<1.15 and not contacts.has(key):
    contacts[key]=true
    _event("contact",[a.id,other],sim.resident(a.id).name+"与"+sim.resident(other).name+"在公共空间短暂停留，谈话内容没有被采集。",a.station)
    break

func _record_frame() -> void:
 var people={}
 for id in actors:
  var a: Dictionary=actors[id]
  people[id]={"position":[a.position.x,a.position.y],"status":a.status,"label":a.label,"station":a.station,"done":a.done,"work":a.work}
 frames.append({"time":elapsed,"actors":people})
func _event(kind: String,people: Array,text: String,station_key: String) -> void:
 var e={"id":"obs_%d_%d" % [int(sim.state.turn)+1,events.size()],"time":snappedf(elapsed,.1),"kind":kind,"people":people,"text":text,"station":station_key,"source":"公共区域观察","basis":"可见位置、动作与对象占用","limit":"可见行为不等于完整动机；私下内容仍需授权与证词。"}
 events.append(e)
 observed.emit(e)

func finish() -> void:
 if not running:return
 running=false
 var final_positions={}
 var history=tracks.duplicate(true)
 for id in actors:
  var a: Dictionary=actors[id]
  sim.decision_overrides[id]=a.action if a.done else "blocked"
  final_positions[id]=[a.position.x,a.position.y]
  history[id].end=final_positions[id]
  history[id].completed=a.done
  history[id].distance=a.distance
  if not a.done:
   a.label="时段结束 / 未完成"
   if a.station != "survey":
    _event("unfinished",[id],sim.resident(id).name+"在截止时没有完成该活动；不记岗位产出。",a.station)
 var field_order: Dictionary = board.get("field_search", {})
 var proof: Dictionary = {}
 if not field_order.is_empty():
  var id := str(field_order.resident_id)
  var a: Dictionary = actors[id]
  var reason := "not_attempted"
  if a.station == "survey":
   if a.done:reason="delivered"
   elif a.field_reason != "":reason=str(a.field_reason)
   elif a.field_phase == "returning":reason="cargo_not_delivered"
   else:reason="interrupted"
  proof={"resident_id":id,"point_id":str(field_order.point_id),"reason":reason,"position":a.position}
 sim.state["replan_events"] = replan_events.duplicate(true)
 var result: Dictionary=sim.execute(board, proof)
 # 段结算后按房间权重生成收集品（常见自动，异常进待确认）
 if sim.has_method("_spawn_collectibles"):
  sim._spawn_collectibles()
 sim.state.actor_positions=final_positions
 sim.state.scene_tracks=history
 sim.state.scene_events=events.duplicate(true)
 _record_frame()
 sim.state.scene_frames=frames.duplicate(true)
 for id in actors:
  var zone=layout.zone_at(actors[id].position)
  sim.state.locations[id]=zone
  sim.resident(id).last_zone=zone
 for e in events:
  sim.state.reports.append({"source":e.source,"kind":"observation","text":e.text,"people":e.people,"basis":e.basis,"limit":e.limit,"turn":sim.state.turn,"event_id":e.id})
 if not sim.state.journal.is_empty():
  sim.state.journal[-1].reports=sim.state.reports.duplicate(true)
  sim.state.journal[-1]["scene_events"]=events.duplicate(true)
 result.reports=sim.state.reports.duplicate(true)
 result["spatial"]={"elapsed":elapsed,"moved":total_moved,"events":events.size()}
 completed.emit(result)

func idle(delta: float) -> void:
 # Autonomous intra-room free movement, with frozen resource/work accounting.
 if running or paused:return
 idle_clock+=delta
 for i in range(actors.size()):
  var id=actors.keys()[i]
  var a: Dictionary=actors[id]
  if sim.state.get("isolation",{}).has(id):
   a.label="限期隔离 / 待下段复核"
   continue
  if not idle_goals.has(id):
   var zone=layout.zone_at(a.position)
   if zone<0:continue
   var safe: Array=layout.safe_points(zone)
   if safe.is_empty():continue
   var goal: Vector2=safe[(i+int(idle_clock))%safe.size()]
   idle_goals[id]={"path":layout.path(a.position,goal),"cursor":0,"pause":1.0+float(i)*.3}
  var data: Dictionary=idle_goals[id]
  if data.pause>0:
   data.pause-=delta
   a.status="idle"
   a.label="自主活动 / 时段未推进"
   continue
  var path: PackedVector2Array=data.path
  if int(data.cursor)>=path.size():
   idle_goals.erase(id)
   continue
  var goal: Vector2=path[int(data.cursor)]
  if a.position.distance_to(goal)<.025:
   data.cursor+=1
  else:
   var next: Vector2=a.position.move_toward(goal,delta*.48)
   if _blocking(id,a.position,next).is_empty():
    a.position=next
    a.status="idle_walk"
    a.label="室内走动 / 时段未推进"
