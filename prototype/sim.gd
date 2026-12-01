extends RefCounted

# Authoritative world state is private to the simulation. Player-facing reports
# contain observations and attributed statements, not this complete state.
const WORLD = preload("res://world_systems.gd")
const CBT = preload("res://cbt_engine.gd")
## 关系维度：信任/亲近/亏欠/畏惧/了解，分维变化，不压成单一好感度
const REL = preload("res://relation_model.gd")
## 世界事件：阈值闸门 + 每段上限 1 条 + 模型只写一句话
const WEG = preload("res://world_event_gen.gd")
const STORYTELLER = preload("res://storyteller_profile.gd")
const FOCUS_SYSTEM = preload("res://focus_system.gd")
const OBS_TRANS = preload("res://observable_transition.gd")
const WATER_ARC = preload("res://water_shortage_arc.gd")
const FIELD = preload("res://field_search.gd")
## 对话/生成客户端（由界面注入）。null = 不调模型，世界事件走确定性模板。
var chat_client = null
## 游戏侧注入的地图（pcg_habitat）；null = 用固定 habitat_layout（headless/测试）
var _layout_override = null
const SCHEMA = 1
## 每个任务两种叫法：档案上怎么写 / 实际在做什么。
## 界面显示两行，不合并。这是同一件事的两种说法，不是两种任务。
const TASKS = {
	"rest": {"label":"休息 / 自主时段", "lived":"歇一会儿", "zone":0, "fatigue":-16, "hours":2},
	"ration": {"label":"配给整理", "lived":"分饭", "zone":1, "fatigue":10, "hours":2},
	"water": {"label":"供水值守", "lived":"看水", "zone":2, "fatigue":10, "hours":2},
	"maintenance": {"label":"设施维护", "lived":"修东西", "zone":2, "fatigue":12, "hours":2},
	"archive": {"label":"记录核查 / 访谈", "lived":"翻本子 / 找人说话", "zone":3, "fatigue":7, "hours":2},
	"care": {"label":"照料与协调", "lived":"照看人", "zone":5, "fatigue":8, "hours":2},
	"liaison": {"label":"通讯 / 外部协商", "lived":"跟外面搭话", "zone":5, "fatigue":7, "hours":2},
	"survey": {"label":"搜查与送交", "lived":"查找后备物资", "zone":2, "fatigue":10, "hours":2},
}
const TASK_ORDER = ["rest", "ration", "water", "maintenance", "archive", "care", "liaison"]
const APPROACHES = ["offer", "negotiate", "order", "force"]
const APPROACH_LABELS = ["提出安排", "协商 / 替代条件", "岗位命令", "申请强制执行"]
const ROUTES = ["standard", "staggered", "proxy"]
const ROUTE_LABELS = ["统一窗口", "错峰领取（降低可见同时出勤）", "允许代领（登记需复核）"]
const RECORDS = ["preserve", "audit", "publish", "restrict"]
const RECORD_LABELS = ["保全，不扩散", "限定用途复核", "公开流通（授权另核）", "限制流通（本段）"]
const ALLOCATIONS = ["equal", "need", "performance"]
const ALLOCATION_LABELS = ["等量配给", "优先疲劳与未获供给者", "额外份额优先在岗者"]
const ZONES = ["居住 / 休息", "餐厅 / 配给", "资源 / 维护", "评估 / 档案", "隔离 / 复核", "议事 / 通讯"]
const SHIFT_TITLES = ["第一班 · 可见的参与", "第二班 · 统一的记录", "第三班 · 文明的成果"]
const FOCUS = [
	"互助代领与真实劳动没有被同一份记录容纳。先维持基本供给，再核查谁被遗漏。",
	"上级将自述与申诉网络列为潜在反叛。要求停止未经授权的材料流通。",
	"评审要求一份没有矛盾的文明成果。旧记录、个人边界与资源外部性正在回来。"
]
const SHIFT_ORDERS = [
	"本班指标：完成配给登记并保持岗位参与。窗口记录领取人；代领与实际接收的差异需核查。",
	"上级要求：把非正式自述/申诉网络列为潜在反叛，暂停未经授权的档案流通；仍须保留异议与授权状态。",
	"评审要求：交出可展示的文明成果。外部接收点可拒收；转运登记不等于实际接收。"
]

var config: Dictionary = {}
var state: Dictionary = {}
var habitat

var rng = RandomNumberGenerator.new()
var _survival_res = null
var voice = null
var last_debug: Array = []
var decision_overrides: Dictionary = {}
var decision_layer = null
var last_explanation: Dictionary = {}
var last_score_parts: Dictionary = {}
## Recent successful save/load location, for player-facing status.
var last_save_path := ""
var portable_save_directory := ""
## 经济循环（收集品/耐用件/配方）。为 null 时生产走旧的人数公式。
var econ = null
var audit = null
## 世界系统总成：涌现 / 社交记忆 / 经济 / 共病 / 动态响应的唯一接线点。
var systems = null
var focus_system = FOCUS_SYSTEM.new()

func _init() -> void:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/balance.json"))
	if parsed is Dictionary:
		config = parsed
	# 两层决策层：合法性 / 意愿分离。加载失败时 decision_candidates 自动退回旧公式。
	var DL = load("res://decision_layer.gd")
	if DL != null:
		decision_layer = DL.new()
		decision_layer.setup()
	# MOSS 式可审计记录层：每次决策留一条结构化 trace，可回溯、可查询。
	var MA = load("res://moss_audit.gd")
	if MA != null:
		audit = MA.new()

## 开新局。
## roster_override：入局链（标题→剧本→捏人）已经产出名单时直接使用，
##   不再"先造 6 个默认人物再整体替换"——那会让 state 里一半字段属于被丢掉的人。
## resident_count：显式人数；<1 时按剧本/配置决定。
func new_game(world_seed: int = 177162, roster_override: Array = [], resident_count: int = -1) -> void:
	_survival_res = null
	econ = null
	systems = null
	_behaviour_spectra.clear()
	rng.seed = world_seed
	# 角色一律由 resident_factory 生成（姓名来自 data/names/*.json 的四套文化包）。
	# 人数优先级：显式参数 > 配置 resident_count > 契约默认 8。
	# 这里不再写死 6：主流程人数由剧本与工厂决定，6 只是 intake_reduced 这一档。
	var FACTORY = load("res://resident_factory.gd")
	var count := resident_count
	if count < 1:
		count = int(config.get("resident_count", 8))
	elif not config.is_empty() and not config.has("resident_count"):
		config["resident_count"] = count
	var roster: Array = []
	if roster_override is Array and not roster_override.is_empty():
		roster = roster_override.duplicate(true)
		count = roster.size()
	elif FACTORY != null:
		var factory = FACTORY.new()
		factory.setup(world_seed)
		roster = factory.make_roster(count, world_seed)
	else:
		# 极端兜底：工厂不可用时才退回固定名单，并在状态里标记 degraded
		var fallback = JSON.parse_string(FileAccess.get_file_as_string("res://data/residents.json"))
		roster = fallback if fallback is Array else []

	state = {
		"schema":SCHEMA, "seed":world_seed, "turn":0, "shift":0, "phase":"planning", "finished":false,
		"residents":[], "relationships":{}, "stock":{"food":int(config.get("initial_rations",16)),"water":int(config.get("initial_water",22)),"parts":int(config.get("initial_parts",8))},
		"initial_stock":{}, "focus":{}, "feedback":{}, "environment_summary":{}, "goal_updates":[],
		"recorded_stock":{}, "reliability":74, "pollution":18, "order":58, "scrutiny":12, "assessment":32,
		"evidence":0, "autonomy":46, "external":44, "coercions":0, "privacy_breaches":0,
		"unserved":0, "mutual_aid":0, "overreach":0, "reports":[], "journal":[], "handover":[],
		"known_links":[], "profile_notes":{}, "locations":{}, "last_board":{}, "classification":[],
		"settings":{"clinical":true,"low_effects":false,"fade":true}, "rng_state":0,
		"isolation":{}, "locked_rooms":{}, "facility_faults":{}, "environment_revision":0, "environment_events":[], "environment_blocked_path":false, "ending":{}, "debug_events":[], "model_calls":0, "deaths":[], "survival":{},
		"scene_tracks":{}, "scene_events":[], "scene_frames":[], "replan_events":[], "actor_positions":{}, "tutorial":{}, "tutorial_step":0,
		"narrator": STORYTELLER.default_profile(world_seed),
		# 世界系统总成的状态容器：涌现事件 / 社交记忆 / 经济链路。
		# 放在 state 里而不是成员变量上，存档与回放才能一起保存。
		"systems": WORLD.new().init_state(),
		"degraded_roster": roster.is_empty()
	}
	for base in roster:
		var p: Dictionary = base.duplicate(true)
		# 工厂已给出部分状态；这里只补齐运行期字段，不覆盖已有值。
		if not p.has("fatigue"): p["fatigue"] = rng.randi_range(20,50)
		if not p.has("privacy"): p["privacy"] = rng.randi_range(38,72)
		if not p.has("trust"): p["trust"] = rng.randi_range(38,64)
		if not p.has("anger"): p["anger"] = rng.randi_range(8,24)
		if not p.has("solidarity"): p["solidarity"] = rng.randi_range(35,65)
		if not p.has("self_interest"): p["self_interest"] = rng.randi_range(22,68)
		p["history_level"] = int(p.get("history_level", 0))
		p["completed"] = int(p.get("completed", 0))
		p["memory"] = p.get("memory", [])
		p["known_response"] = str(p.get("known_response", "尚未沟通"))
		p["last_action"] = str(p.get("last_action", "未入班"))
		p["unmet"] = int(p.get("unmet", 0))
		p["last_zone"] = int(p.get("last_zone", 0))
		# 生存管线字段（survival_layer 需要）
		p["wellness"] = int(p.get("wellness", 100))
		p["sick"] = bool(p.get("sick", false))
		p["dead"] = bool(p.get("dead", false))
		p["death_record"] = p.get("death_record", {})
		p["shortage_streak"] = int(p.get("shortage_streak", 0))
		state.residents.append(p)
		state.profile_notes[p.id] = [str(p.get("self_note", ""))]
		state.locations[p.id] = 0
		state.actor_positions[p.id] = _resident_start_position(state.residents.size()-1)
	for p in state.residents:
		state.relationships[p.id] = {}
		for q in state.residents:
			if p.id != q.id:
				state.relationships[p.id][q.id] = rng.randi_range(15,65)
	# 关系核：随机挑两组「已有联系」的人，而不是写死 lin/cen/wen。
	# 这样换姓名包、换人数都不会崩。
	if state.residents.size() >= 2:
		var a: String = str(state.residents[0].id)
		var b: String = str(state.residents[1].id)
		state.relationships[a][b] = rng.randi_range(58,75)
		state.known_links.append("%s:%s" % [a, b])
	if state.residents.size() >= 3:
		var b2: String = str(state.residents[1].id)
		var c: String = str(state.residents[2].id)
		state.relationships[b2][c] = rng.randi_range(54,74)
		state.known_links.append("%s:%s" % [b2, c])
	if state.residents.size() >= 4:
		var c2: String = str(state.residents[2].id)
		var d: String = str(state.residents[3].id)
		state.relationships[c2][d] = rng.randi_range(48,70)
	state.recorded_stock = state.stock.duplicate(true)
	state.initial_stock = state.stock.duplicate(true)
	state.rng_state = rng.state
	decision_overrides.clear()
	last_debug.clear()
	_refresh_focus()

## 入口链写入本局讲解员；配置只影响提示和事件关注权重，不绕过规则。
func set_narrator_profile(profile: Dictionary) -> void:
	state["narrator"] = STORYTELLER.from_scenario(profile, int(state.get("seed", 0)))
	state["narrator"]["last_hint"] = STORYTELLER.hint(state["narrator"], state)

func narrator_profile() -> Dictionary:
	var profile: Dictionary = state.get("narrator", {})
	if profile.is_empty():
		profile = STORYTELLER.default_profile(int(state.get("seed", 0)))
	state["narrator"] = STORYTELLER.normalize(profile)
	return state["narrator"].duplicate(true)

func narrator_hint() -> String:
	return STORYTELLER.hint(narrator_profile(), state)

func _advance_narrator(report_turn: int) -> void:
	state["narrator"] = STORYTELLER.advance(narrator_profile(), state, report_turn)

func player_registered_stock() -> Dictionary:
	# 登记量是玩家视图，不用于扣减或代替权威实物。
	var visible: Dictionary = state.get("recorded_stock", state.get("stock", {})).duplicate(true)
	if _survival_res != null and _survival_res.resource != null:
		visible = _survival_res.stocks_visible().duplicate(true)
		visible["food"] = int(visible.get("food", 0)) + int(visible.get("processed_food", 0))
	return visible

func _focus_player_state() -> Dictionary:
	var view := state.duplicate(false)
	view["stock"] = player_registered_stock()
	return view

func _refresh_focus() -> Dictionary:
	var focus: Dictionary = focus_system.snapshot(_focus_player_state(), state.get("last_board", {}))
	state["focus"] = focus
	return focus

func focus_view() -> Dictionary:
	return _refresh_focus()

func resource_brief() -> Dictionary:
	return focus_system.resource_brief(_focus_player_state())

func feedback_view() -> Dictionary:
	var result: Dictionary = state.get("feedback", {}).duplicate(true)
	if result.is_empty():
		return result
	result["stock_before"] = result.get("player_stock_before", {}).duplicate(true)
	result["stock_after"] = result.get("player_stock_after", {}).duplicate(true)
	result["stock_delta"] = result.get("player_stock_delta", {}).duplicate(true)
	(result.get("survival", {}) as Dictionary).erase("gap")
	(result.get("mental", {}) as Dictionary).erase("avg_trust")
	(result.get("focus", {}).get("metrics", {}) as Dictionary).erase("avg_trust")
	result["headline"] = _feedback_headline(result.get("outputs", {}), result.get("stock_delta", {}), result.get("focus", {}))
	return result

func observable_npc_state(person_id: String, assignment: Dictionary, board: Dictionary, environment: Dictionary = {}, social: Dictionary = {}) -> Dictionary:
	var p: Dictionary = resident(person_id)
	if p.is_empty():
		return {}
	var env := environment.duplicate(true)
	if not env.has("pollution"): env["pollution"] = int(state.get("pollution", 0))
	if not env.has("resource_shortage"): env["resource_shortage"] = "warning" if int(state.get("unserved", 0)) > 0 else "none"
	if not env.has("locked_target"): env["locked_target"] = not str(board.get("isolate", "")).is_empty()
	if not env.has("facility_fault"): env["facility_fault"] = int(state.get("reliability", 100)) < 30
	var bt := board.duplicate(true)
	bt["approach"] = str(assignment.get("approach", board.get("approach", "offer")))
	return OBS_TRANS.new().observable_snapshot(p, env, social, bt)

func observable_npc_transition(person_id: String, assignment: Dictionary, board: Dictionary, action: String, environment: Dictionary = {}, social: Dictionary = {}) -> Dictionary:
	var snapshot := observable_npc_state(person_id, assignment, board, environment, social)
	if snapshot.is_empty():
		return {"ok": false, "reason": "resident_not_found"}
	var result: Dictionary = OBS_TRANS.new().transition(snapshot, action, int(state.get("seed", 0)) + int(state.get("turn", 0)))
	result["ok"] = true
	result["public"] = OBS_TRANS.new().public_result(result)
	return result

func record_public_goal_update(resident_id: String, public_goal: String, source: String) -> void:
	var person := resident(resident_id)
	if person.is_empty():return
	var old := str(person.get("goal_public", ""))
	person["goal_public"] = public_goal
	person["goal_changed"] = old != public_goal
	if old == public_goal:return
	var updates: Array=state.get("goal_updates", [])
	updates.append({"resident_id":resident_id,"old_public_goal":old,"new_public_goal":public_goal,"source":source,"turn":int(state.get("turn",0)),"revision":int(state.get("environment_revision",0))})
	if updates.size()>64:updates=updates.slice(updates.size()-64,updates.size())
	state["goal_updates"]=updates

func environment_public_summary() -> Dictionary:
	var locks: Dictionary = state.get("locked_rooms", {})
	var faults: Dictionary = state.get("facility_faults", {})
	var reliability := int(state.get("reliability", 100))
	var pollution := int(state.get("pollution", 0))
	var fault_rows: Array = []
	for facility_id in faults:
		var fault: Dictionary = faults[facility_id]
		fault_rows.append({"facility_id":str(facility_id), "room_id":str(fault.get("room_id", "")), "source":str(fault.get("source", "")), "turn":int(fault.get("turn", 0))})
	fault_rows.sort_custom(func(a: Dictionary, b: Dictionary): return str(a.facility_id) < str(b.facility_id))
	return {
		"pollution": pollution, "pollution_band": 2 if pollution >= 60 else (1 if pollution >= 30 else 0),
		"reliability": reliability, "reliability_band": 2 if reliability < 30 else (1 if reliability < 60 else 0),
		"facility_fault": not fault_rows.is_empty() or reliability < 30, "facility_faults": fault_rows,
		"locked_rooms": locks.keys(), "locked_count": locks.size(),
		"has_locked_rooms": not locks.is_empty(),
		"revision": int(state.get("environment_revision", 0)),
		"public_goal_updates": (state.get("goal_updates", []) as Array).slice(maxi(0, (state.get("goal_updates", []) as Array).size() - 8), (state.get("goal_updates", []) as Array).size()),
	}

func _facility_room_id(facility_id: String) -> String:
	var explicit := facility_id
	var aliases := {"water":"maintenance", "purifier":"maintenance", "maintenance":"maintenance", "workbench":"maintenance"}
	var wanted: String = str(aliases.get(facility_id, explicit))
	var manifest: Dictionary = state.get("manifest", {})
	for room in manifest.get("rooms", []):
		var rid := str(room.get("id", ""))
		var archetype := str(room.get("archetype", ""))
		if rid == facility_id or rid == wanted or archetype == facility_id or archetype == wanted:
			return rid
	return wanted

func facility_fault_active(facility_id: String) -> bool:
	return (state.get("facility_faults", {}) as Dictionary).has(facility_id)

func facility_fault_room(facility_id: String) -> String:
	return _facility_room_id(facility_id)

func station_facility_id(station_key: String) -> String:
	return {"maintenance":"maintenance", "water":"water"}.get(station_key, "")

func station_available(station_key: String) -> bool:
	var fid := station_facility_id(station_key)
	return fid.is_empty() or not facility_fault_active(fid)

func raise_facility_fault(facility_id: String, source: String = "incident", severity: int = 24) -> Dictionary:
	var fid := facility_id.strip_edges()
	if fid.is_empty():
		return {"ok":false, "changed":false, "reason":"empty_facility"}
	var faults: Dictionary = state.get("facility_faults", {}).duplicate(true)
	if faults.has(fid):
		return {"ok":true, "changed":false, "reason":"already_active", "environment":environment_public_summary()}
	var room_id := _facility_room_id(fid)
	var revision := int(state.get("environment_revision", 0)) + 1
	faults[fid] = {"facility_id":fid, "room_id":room_id, "source":source, "severity":maxi(1, severity), "turn":int(state.get("turn", 0)), "revision":revision}
	state["facility_faults"] = faults
	state["reliability"] = maxi(0, int(state.get("reliability", 100)) - maxi(1, severity))
	state["environment_revision"] = revision
	var events: Array = state.get("environment_events", [])
	events.append({"kind":"facility_fault", "facility_id":fid, "room_id":room_id, "source":source, "severity":maxi(1, severity), "revision":revision, "turn":int(state.get("turn", 0))})
	if events.size() > 64: events = events.slice(events.size() - 64, events.size())
	state["environment_events"] = events
	state["environment_summary"] = environment_public_summary()
	return {"ok":true, "changed":true, "facility_id":fid, "room_id":room_id, "environment":environment_public_summary()}

func resolve_facility_fault(facility_id: String, source: String = "maintenance") -> Dictionary:
	var fid := facility_id.strip_edges()
	var faults: Dictionary = state.get("facility_faults", {}).duplicate(true)
	if not faults.has(fid):
		return {"ok":true, "changed":false, "environment":environment_public_summary()}
	var room_id := str((faults[fid] as Dictionary).get("room_id", _facility_room_id(fid)))
	faults.erase(fid)
	var revision := int(state.get("environment_revision", 0)) + 1
	state["facility_faults"] = faults
	state["environment_revision"] = revision
	var events: Array = state.get("environment_events", [])
	events.append({"kind":"facility_fault_resolved", "facility_id":fid, "room_id":room_id, "source":source, "revision":revision, "turn":int(state.get("turn", 0))})
	if events.size() > 64: events = events.slice(events.size() - 64, events.size())
	state["environment_events"] = events
	state["environment_summary"] = environment_public_summary()
	return {"ok":true, "changed":true, "facility_id":fid, "room_id":room_id, "environment":environment_public_summary()}

func _known_room_id(room_id: String) -> bool:
	if room_id.is_empty():
		return false
	if _layout_override != null and _layout_override.has_method("_room_virtual"):
		return not (_layout_override._room_virtual(room_id) as Dictionary).is_empty()
	var manifest: Dictionary = state.get("manifest", {})
	var rooms: Array = manifest.get("rooms", [])
	if rooms.is_empty():
		return true
	for room in rooms:
		if str(room.get("id", "")) == room_id:
			return true
	return false

func set_room_access(room_id: String, locked: bool, source: String = "operator") -> Dictionary:
	if room_id.is_empty():
		return {"ok": false, "reason": "empty_room"}
	if not _known_room_id(room_id):
		return {"ok": false, "reason": "unknown_room"}
	var locks: Dictionary = state.get("locked_rooms", {}).duplicate(true)
	var was_locked := locks.has(room_id)
	if locked: locks[room_id] = true
	else: locks.erase(room_id)
	if was_locked == locked:
		return {"ok": true, "changed": false, "environment": environment_public_summary()}
	state["locked_rooms"] = locks
	state["environment_blocked_path"] = not locks.is_empty()
	state["environment_revision"] = int(state.get("environment_revision", 0)) + 1
	var events: Array = state.get("environment_events", [])
	events.append({"kind":"access_changed", "room_id":room_id, "locked":locked, "source":source, "revision":int(state.environment_revision), "turn":int(state.turn)})
	if events.size() > 64: events = events.slice(events.size() - 64, events.size())
	state["environment_events"] = events
	if _layout_override != null and _layout_override.has_method("set_room_locked"):
		_layout_override.set_room_locked(room_id, locked)
	if _survival_res != null and _survival_res.resource != null:
		_survival_res.resource.set_blocked_rooms(locks)
	state["environment_summary"] = environment_public_summary()
	return {"ok": true, "changed": true, "environment": environment_public_summary()}

func environment_events() -> Array:
	return (state.get("environment_events", []) as Array).duplicate(true)

func observable_environment() -> Dictionary:
	var summary := environment_public_summary()
	return {"pollution":int(summary.pollution), "locked_target":false,
		"locked_rooms":(summary.get("locked_rooms", []) as Array).duplicate(), "has_locked_rooms":bool(summary.get("has_locked_rooms", false)),
		"blocked":bool(summary.get("has_locked_rooms", false)), "resource_shortage":"critical" if int(state.get("unserved", 0)) >= 2 else ("warning" if int(state.get("unserved", 0)) > 0 else "none"),
		"facility_fault":bool(summary.facility_fault)}

func public_goal_updates() -> Array:
	return (state.get("goal_updates", []) as Array).duplicate(true)

func latest_public_environment_notice() -> String:
	var events: Array=state.get("environment_events", [])
	if events.is_empty():return ""
	var event:Dictionary=events[-1]
	var kind:=str(event.get("kind", ""))
	if kind in ["facility_fault", "facility_fault_resolved"]:
		var facility:=str(event.get("facility_id", event.get("room_id", "设施")))
		return "设施%s · %s" % ["故障" if kind=="facility_fault" else "已恢复", facility]
	var label:Dictionary=room_public_label(str(event.get("room_id", "")))
	return "%s · %s" % [str(label.get("name", "通路")), "门禁已限制" if bool(event.get("locked", false)) else "门禁已开放"]

func room_public_label(room_id: String) -> Dictionary:
	var manifest:Dictionary=state.get("manifest", {})
	for room in manifest.get("rooms", []):
		if str(room.get("id", ""))==room_id:
			return {"name":str(room.get("label", room_id)),"floor":int(room.get("floor",1)),"kind":str(room.get("archetype", ""))}
	return {"name":room_id,"floor":1,"kind":""}
func resident(person_id: String) -> Dictionary:
	for p in state.get("residents",[]):
		if p.id == person_id:
			return p
	return {}

## 所有人都不在了：班次仍然要结束，不能卡住。
func all_dead() -> bool:
	var alive := 0
	for p in state.residents:
		if not bool(p.get("dead", false)):
			alive += 1
	return alive == 0

func default_board() -> Dictionary:
	# 不再按固定顺序轮转。按技能熟练度 / 目标 / 疲劳 / 意愿加权调度。
	var director = preload("res://role_director.gd").new()
	var capacity = {"ration": 2, "water": 2, "maintenance": 2, "archive": 2, "care": 2, "liaison": 1}
	var sched: Dictionary = director.schedule(state.residents, capacity, float(state.get("hour", 0.0)))
	var assignments = {}
	for pid in sched:
		var task := str(sched[pid].task)
		assignments[pid] = {"task": task, "approach": "offer", "score": float(sched[pid].score),
			"reason": str(sched[pid].detail.get("goal_note", ""))}
	# 已死亡 / 未被调度到的居民也必须出现在板面上。
	# 否则 validate_board 会以「缺少安排」拒绝执行，整局在有人死亡后永久卡死（实测复现）。
	for p in state.residents:
		if not assignments.has(p.id):
			var dead := bool(p.get("dead", false))
			assignments[p.id] = {"task": "rest", "approach": "offer", "score": 0.0,
				"reason": "已死亡：不再安排工作" if dead else "未被调度：本段待定"}
	return {"assignments":assignments,"route":"staggered","allocation":"equal","records":"preserve", "isolate":"", "reason":"", "attribution":"unknown"}

func turn_label() -> String:
	var per = int(config.get("segments_per_shift",3))
	var shift_index = mini(int(state.get("turn",0)) / per, SHIFT_TITLES.size()-1)
	return "%s · 第 %d / %d 段" % [SHIFT_TITLES[shift_index],int(state.get("turn",0)) % per+1,per]

func current_focus() -> String:
	return FOCUS[mini(int(state.get("shift",0)),2)]

func known_hint(person_id: String, task_id: String, approach: String, board: Dictionary) -> String:
	var p = resident(person_id)
	if p.is_empty():
		return "无此人"
	if task_id == "rest":
		return "留出2工时自主安排；不保证用于休息。"
	if int(p.fatigue) >= 72:
		return "已知条件：本人报告明显疲劳，希望休息或替班。"
	if approach == "force":
		return "强制申请：需理由，留痕并增加审查；不保证服从。"
	if task_id == "archive" and board.get("records","preserve") == "publish" and p.fear in ["privacy","exposure"]:
		return "已知拒绝：未授权公开私人材料；核查不等于公开许可。"
	if approach == "order" and not p.skills.has(task_id):
		return "岗位不匹配：可能要求培训、替代任务或拒绝。"
	if not p.skills.has(task_id):
		return "可协调，非擅长岗位；产出下降，工时不变。"
	return "2工时；已有经验。愿意尝试不等于保证完成。"

func field_search_rows() -> Array:
	return FIELD.public_rows(_field_manifest(), state.get("field_recovered", {}), state.get("locked_rooms", {}))

func _field_manifest() -> Dictionary:
	return _layout_override.manifest if _layout_override != null and _layout_override.has_method("content_layer") else {}

func field_search_spec(plan: Dictionary) -> Dictionary:
	var point_id := str(plan.get("field_search", {}).get("point_id", ""))
	if point_id.is_empty() or state.get("field_recovered", {}).has(point_id):
		return {}
	return FIELD.lookup(_field_manifest(), point_id)

func effective_assignment(person_id: String, plan: Dictionary) -> Dictionary:
	var assignment: Dictionary = plan.get("assignments", {}).get(person_id, {})
	if str(plan.get("field_search", {}).get("resident_id", "")) != person_id:
		return assignment
	var field_assignment := assignment.duplicate(true)
	field_assignment["task"] = "survey"
	field_assignment["approach"] = "offer"
	return field_assignment

func _field_delivery_matches(plan: Dictionary, proof: Dictionary) -> bool:
	var order: Dictionary = plan.get("field_search", {})
	if str(proof.get("reason", "")) != "delivered" or order.is_empty() or _survival_res == null:
		return false
	if order.resident_id != proof.get("resident_id", "") or order.point_id != proof.get("point_id", ""):
		return false
	var spec := field_search_spec(plan)
	if spec.is_empty():
		return false
	var locks: Dictionary = state.get("locked_rooms", {})
	var position: Vector2 = proof.get("position", Vector2.INF)
	var drop: Vector2 = _layout_override.content_target(str(spec.receiving.id), spec.receiving.position)
	return position.is_finite() and drop.distance_to(position) <= 0.10 and not locks.has(spec.room.id) and not locks.has(spec.receiving.id)

func _settle_field_search(plan: Dictionary, actions: Dictionary, proof: Dictionary, turn: int) -> void:
	state["field_receipt"] = {}
	var order: Dictionary = plan.get("field_search", {})
	if order.is_empty():
		return
	var pid := str(order.get("resident_id", ""))
	var point_id := str(order.get("point_id", ""))
	var spec := field_search_spec(plan)
	var receipt := {"resident_id":pid, "point_id":point_id, "turn":turn, "status":"not_attempted", "text":""}
	var delivery: Dictionary = {}
	if not spec.is_empty() and str(proof.get("resident_id", "")) == pid and str(proof.get("point_id", "")) == point_id:
		receipt.status = str(proof.get("reason", "interrupted"))
		if actions.get(pid, "") == "assigned" and _field_delivery_matches(plan, proof):
			var position: Vector2 = proof.position
			var item: Dictionary = spec.container.supply
			delivery = _survival_res.resource.receive_field_supply(point_id, str(item.kind), int(item.amount), str(spec.receiving.id), int(spec.receiving.floor), position)
	if not delivery.is_empty():
		var recovered: Dictionary = state.get("field_recovered", {})
		recovered[point_id] = turn
		state["field_recovered"] = recovered
		receipt["stack_id"] = str(delivery.id)
		receipt.text = "带回 %s ×%d，已送达%s；尚未登记。" % [str(delivery.label), int(delivery.amount), str(spec.receiving.label)]
	else:
		if receipt.status == "delivered": receipt.status = "storage_unavailable"
		receipt.text = FIELD.receipt_text(str(receipt.status)) + "；不记新增物资。"
	state["field_receipt"] = receipt
	_add_report("后勤搜查回执", "field_search", str(receipt.text), [pid], "搜查与收货记录", "只记本次交接，不代表其余库位已盘清。", str(spec.get("room", {}).get("id", "")))

func validate_board(board: Dictionary) -> Array:
	var errors: Array = []
	if state.get("finished",false):
		errors.append("本流程已结算，请重新开局。")
	if state.get("phase","planning") != "planning":
		errors.append("先确认段末报告与交班。")
	var assignments = board.get("assignments",{})
	for p in state.get("residents",[]):
		# 死亡居民不再需要安排：要求给死者排班会让人一死就再也交不出板。
		if bool(p.get("dead", false)):
			continue
		if not assignments.has(p.id):
			errors.append("缺少 %s 的安排。" % p.name)
			continue
		var a = assignments[p.id]
		if not TASK_ORDER.has(a.get("task","")) or not APPROACHES.has(a.get("approach","")):
			errors.append("%s 的安排不合法。" % p.name)
		if a.get("approach","") == "force" and str(board.get("reason","")).strip_edges().is_empty():
			errors.append("强制申请必须写明理由。")
	if not ROUTES.has(board.get("route","")) or not RECORDS.has(board.get("records","")) or not ALLOCATIONS.has(board.get("allocation","")):
		errors.append("流程选项无效。")
	var isolation_id = str(board.get("isolate",""))
	if not isolation_id.is_empty():
		if resident(isolation_id).is_empty():
			errors.append("隔离对象无效。")
		if str(board.get("reason","")).strip_edges().is_empty():
			errors.append("隔离申请必须填写理由；期限为一段，下一段开始必须复核。")
	var field_order = board.get("field_search", {})
	if not field_order is Dictionary:
		errors.append("搜查安排格式无效。")
	elif not field_order.is_empty():
		var pid := str(field_order.get("resident_id", ""))
		var p := resident(pid)
		if p.is_empty() or bool(p.get("dead", false)) or pid == isolation_id or field_search_spec(board).is_empty():
			errors.append("搜查需选择可行动的居民和未回收的公共搜查点。")
	return errors

func available_assignment_tasks(person_id: String, plan: Dictionary) -> Array:
	var person := resident(person_id)
	if person.is_empty() or bool(person.get("dead", false)) or bool(state.get("finished", false)) or str(state.get("phase", "")) != "planning":
		return []
	if str(plan.get("isolate", "")) == person_id or (state.get("isolation", {}) as Dictionary).has(person_id):
		return []
	var current: Dictionary = (plan.get("assignments", {}) as Dictionary).get(person_id, {})
	if current.is_empty() or str(plan.get("field_search", {}).get("resident_id", "")) == person_id:
		return []
	var result: Array = []
	var saved_explanation := last_explanation
	var saved_parts := last_score_parts
	for task in TASK_ORDER:
		var proposal := current.duplicate(true)
		proposal["task"] = task
		for candidate in decision_candidates(person_id, proposal, plan):
			if str(candidate.get("id", "")) == "assigned" and bool(candidate.get("legal", false)):
				result.append(task)
				break
	last_explanation = saved_explanation
	last_score_parts = saved_parts
	return result

func field_response_preview(person_id: String, plan: Dictionary) -> String:
	var draft := plan.duplicate(true)
	draft["field_search"] = {"resident_id":person_id}
	var top := ""
	var best := -1.0
	var previous_explanation := last_explanation
	var previous_parts := last_score_parts
	for candidate in decision_candidates(person_id, effective_assignment(person_id, draft), draft):
		if bool(candidate.legal) and float(candidate.score) > best:
			best = float(candidate.score)
			top = str(candidate.id)
	last_explanation = previous_explanation
	last_score_parts = previous_parts
	return str({"assigned":"倾向接单", "rest":"倾向留作休息", "aid":"倾向转去照料", "claim":"倾向先处理自己的领取", "refuse":"倾向提出异议"}.get(top, "暂无预估"))

func apply_native_suggestion(person_id: String, plan: Dictionary, suggestion: Dictionary) -> Dictionary:
	if state.get("phase", "") != "planning" or state.get("finished", false):
		return {"ok":false, "reason":"not_planning"}
	var subject := resident(person_id)
	if subject.is_empty() or bool(subject.get("dead", false)) or str(plan.get("isolate", "")) == person_id:
		return {"ok":false, "reason":"resident_unavailable"}
	if not bool(suggestion.get("ok", false)) or str(suggestion.get("source", "")) != "edge_onnx":
		return {"ok":false, "reason":"model_unavailable"}
	var proposed := str(suggestion.get("action_id", ""))
	var assignment := effective_assignment(person_id, plan)
	for candidate in decision_candidates(person_id, assignment, plan):
		if str(candidate.get("id", "")) == proposed and bool(candidate.get("legal", false)):
			decision_overrides[person_id] = proposed
			var records: Array = state.get("native_decisions", [])
			records.append({"resident_id":person_id, "turn":int(state.get("turn", 0)), "task":str(assignment.get("task", "")), "action_id":proposed, "source":"edge_onnx", "plan":JSON.stringify(plan), "environment_revision":int(state.get("environment_revision",0)), "audit":suggestion.get("audit", {}).duplicate(true)})
			state["native_decisions"] = records
			return {"ok":true, "action_id":proposed}
	return {"ok":false, "reason":"candidate_no_longer_legal"}

func decision_candidates(person_id: String, assignment: Dictionary, board: Dictionary) -> Array:
	var p = resident(person_id)
	var labels := {
		"assigned": {"tags":["岗位","贡献"], "label":"尝试安排的岗位"},
		"rest": {"tags":["休息","边界"], "label":"休息 / 后撤"},
		"aid": {"tags":["互助","关系"], "label":"转向非正式照料"},
		"claim": {"tags":["自利","资源"], "label":"自行争取物资或通道"},
		"refuse": {"tags":["拒绝","隐私"], "label":"拒绝 / 申诉"},
	}
	var candidates: Array = []

	# ── v2：满分 1 分的加权相对归一化 ──
	# 合法性先过滤（硬约束），意愿层在合法候选上用 [0,1] 权重求和，无乘数叠层。
	var legal := {}
	var scores := {}
	var explanation := {}
	var parts := {}
	if decision_layer != null and decision_layer.loaded:
		# state.unserved 是全局「有多少人没被供给」，合法性层需要它来判断「场上有没有照料缺口」。
		# 它不属于 board（玩家排班输入），而是世界状态，所以在这里显式注入。
		var board_ctx: Dictionary = board.duplicate(true)
		board_ctx["unserved"] = int(state.get("unserved", 0))
		legal = decision_layer.legal_candidates(p, assignment, board_ctx)
		var dstate: Dictionary = p.get("defense_state", {})
		var res: Dictionary = decision_layer.score(p, assignment, board_ctx, legal, dstate)
		scores = res.get("scores", {})
		parts = res.get("parts", {})
		explanation = res
	else:
		# 兜底：决策层不可用时，用最朴素的等权（保证离线可玩，但会标记 degraded）
		for cid in labels:
			legal[cid] = {"legal": true, "blocked_by": ""}
			scores[cid] = 0.5
		explanation = {"degraded": true}

	for cid in labels:
		var entry: Dictionary = legal.get(cid, {"legal": true, "blocked_by": ""})
		var is_legal := bool(entry.get("legal", true))
		var blocked_by := str(entry.get("blocked_by", ""))
		if cid == "assigned" and is_legal and not station_available(str(assignment.get("task", ""))):
			is_legal = false
			blocked_by = "facility_fault"
		var score := float(scores.get(cid, 0.0))
		if cid == "assigned" and is_legal and str(assignment.get("task", "")) == "survey":
			# 短而明确的后勤请求更容易被体力充足的居民接受。
			# 高疲劳时加成消失，其余候选继续沿用原规则。
			var stamina := clampf((70.0 - float(p.get("fatigue", 0))) / 45.0, 0.0, 1.0)
			score = minf(1.0, score + 0.24 * stamina)
		candidates.append({
			"id": cid,
			"score": score if is_legal else -1.0,
			"legal": is_legal,
			"blocked_by": blocked_by,
			"tags": labels[cid].tags,
			"label": labels[cid].label,
		})
	last_explanation = explanation
	last_score_parts = parts
	return candidates

## ─── 防御引擎接线 ───────────────────────────────────────────────
## 原工程中 defense_engine.gd 完全无人调用。这里把它接进每一段：
##   事件 → feed_event（累积/触发）→ 写入 p.defense_state → 供 decision_layer 使用
## 防御状态跨段保留（p.defense_state 存在角色字典里），并每段 tick 一次。

var defence_engine = null
var _behaviour_spectra := {}

func _defence():
	if defence_engine == null:
		var DE = load("res://defense_engine.gd")
		if DE != null:
			defence_engine = DE.new()
			defence_engine.setup()
	return defence_engine

## 把本段的岗位安排翻译成防御引擎能理解的事件标签。
## ── 激活区词表（2026-11-11 全盘设计）──
## 每个标签要么与 defenses.json 某条触发语完全相同，要么共享其关键词；
## 全部来自游戏里真实可体验的局面（排班方式/记录处理/同区人数/健康值/段末行为结果/面板沟通）。
## activation_zone_probe 用这张词表做逐条点燃测试；图谱按测试结果剔除从未激活的防御。
const DEFENCE_TAG_VOCABULARY := [
	"强制", "被催", "被问感受", "回忆过去", "被指出", "质疑", "有人表达强烈情绪",
	"交接", "任务被否定", "觉得不公平", "身体发出信号",
	"连续加班", "换班", "人多", "背后有人", "进入陌生空间", "自己被点名", "被要求表态",
	"有人对自己冷淡", "被批评", "被质疑装病", "冲突现场", "气氛沉重", "被要求忍",
	"感到失控", "被逼问", "情绪累积到临界", "被问到特定事件", "回到相似空间",
	"看到相关的人", "接近特定房间", "有人提起某件事", "看到比自己弱的人", "孤独时",
	"目睹他人痛苦", "有人开始哭", "被关心", "被表扬", "被分配任务", "需要维持功能",
	"被上级肯定", "获得一点权力", "被照顾", "被感谢", "遇到一个特别照顾他的人",
	"被拒绝", "分配不均", "被同一个人既帮助又拒绝", "对方示弱", "和在意的人独处",
	"对方沉默", "关系变近", "无事可做", "有人做得比他好", "任务分配给别人",
	"被理想化对象忽视", "关系断裂", "和某人有矛盾",
	"被问状态", "被对方看见", "被理解的感觉",
]

func _event_tags_for(p: Dictionary, a: Dictionary, board: Dictionary) -> Array:
	var tags: Array = []
	var task := str(a.get("task", ""))
	var approach := str(a.get("approach", "offer"))
	var records := str(board.get("records", ""))
	var fatigue := int(p.get("fatigue", 0))
	var wellness := int(p.get("wellness", 100))
	var anger := int(p.get("anger", 0))
	var trust := int(p.get("trust", 50))
	var zone := int(TASKS.get(task, {}).get("zone", 0))
	var pid := str(p.get("id", ""))
	# 同区人数：上一段的落位就是这一段的到场
	var occ := {}
	for q in state.locations:
		var z := int(state.locations[q])
		occ[z] = int(occ.get(z, 0)) + 1
	var crowd := int(occ.get(zone, 0))
	if approach == "force":
		tags.append("强制")
		tags.append("被催")
	if approach == "order":
		tags.append("被催")
	if task == "archive":
		tags.append("被问感受")
		tags.append("回忆过去")
		tags.append("有人提起某件事")
		if records in ["audit", "publish"]:
			tags.append("被问到特定事件")
		if records == "publish":
			tags.append("自己被点名")
			tags.append("被要求表态")
		if approach == "force":
			tags.append("被逼问")
		if int(p.get("last_zone", -1)) == zone:
			tags.append("回到相似空间")
		if crowd >= 2:
			tags.append("看到相关的人")
		if str(p.get("fear", "")) in ["privacy", "exposure"]:
			tags.append("接近特定房间")
	if records in ["audit", "publish"]:
		tags.append("被指出")
		tags.append("质疑")
	if task == "care":
		tags.append("有人表达强烈情绪")
		tags.append("目睹他人痛苦")
	if task == "ration" or task == "water":
		tags.append("交接")
	if task == "maintenance":
		tags.append("任务被否定")
		if fatigue > 70:
			tags.append("被质疑装病")
	if int(p.get("unmet", 0)) > 0:
		tags.append("觉得不公平")
	if fatigue > 70:
		tags.append("身体发出信号")
	# ── 新增激活区：全部来自可观察的世界状态 ──
	if fatigue > 80:
		tags.append("连续加班")
	if p.has("last_task") and str(p.get("last_task", "")) != task:
		tags.append("换班")
	if crowd >= 3:
		tags.append("人多")
	elif crowd >= 2 and task in ["water", "liaison"]:
		tags.append("背后有人")
	elif crowd <= 1 and fatigue > 60:
		tags.append("孤独时")
	if not (p.get("visited_zones", []) as Array).has(zone):
		tags.append("进入陌生空间")
	if trust < 25:
		tags.append("有人对自己冷淡")
	if approach in ["force", "order"] and records in ["audit", "publish"]:
		tags.append("被批评")
	if approach == "force" and records in ["audit", "publish"]:
		tags.append("冲突现场")
		tags.append("气氛沉重")
	if approach == "offer":
		tags.append("被关心")
	if str(board.get("isolate", "")) == pid:
		tags.append("被限制接触")
		tags.append("无法离开")
	if approach == "negotiate":
		tags.append("被表扬")
	if wellness < 30 and task != "rest":
		tags.append("被要求忍")
		tags.append("需要维持功能")
	if wellness < 20:
		tags.append("感到失控")
	if anger > 75:
		tags.append("情绪累积到临界")
	if task != "rest":
		tags.append("被分配任务")
	for q in state.residents:
		var qid := str(q.get("id", ""))
		if qid == pid or bool(q.get("dead", false)):
			continue
		if int(q.get("wellness", 100)) < 12 and int(state.locations.get(qid, -1)) == zone:
			tags.append("有人开始哭")
			break
	if wellness > 70:
		for q in state.residents:
			if str(q.get("id", "")) != pid and int(q.get("wellness", 100)) < 30:
				tags.append("看到比自己弱的人")
				break
	return tags


## 记录到访区（陌生空间激活区用）
func _mark_visited(p: Dictionary, a: Dictionary) -> void:
	var task := str(a.get("task", ""))
	var zone := int(TASKS.get(task, {}).get("zone", 0))
	if not p.has("visited_zones"):
		p["visited_zones"] = []
	if not (p["visited_zones"] as Array).has(zone):
		(p["visited_zones"] as Array).append(zone)

func _feed_defence_events(p: Dictionary, a: Dictionary, board: Dictionary, segment: int) -> void:
	var de = _defence()
	if de == null:
		return
	if not p.has("defense_state"):
		p["defense_state"] = de.init_state()
	if not _behaviour_spectra.has(p.id):
		_behaviour_spectra[p.id] = de.init_behavior_spectrum()
	_mark_visited(p, a)

	var tags := _event_tags_for(p, a, board)
	_feed_tags(de, p, tags, segment, 1.0)
	# 认知行为层：本段事件标签先存起来，段末与"结果标签"合并后一起再评估
	p["segment_tags"] = tags.duplicate()

	# 条件 → 防御易感性：某些状态下对应防御更容易被点燃（Q3 的间接通道）
	var cond_id := str((p.get("psyche", {}) as Dictionary).get("condition_id", ""))
	if not cond_id.is_empty() and decision_layer != null:
		var boost: Dictionary = (decision_layer.cfg.get("condition_to_defence", {}) as Dictionary).get(cond_id, {})
		var own := str((p.get("psyche", {}) as Dictionary).get("defense_id", ""))
		if boost.has(own):
			_feed_tags(de, p, tags, segment, 1.2)

	de.tick(p.defense_state)


## 统一的点燃入口：喂标签 → 记录行为谱与记忆
func _feed_tags(de, p: Dictionary, tags: Array, segment: int, inten: float) -> void:
	if tags.is_empty():
		return
	var triggered: Array = de.feed_event(p.defense_state, tags, {"segment": segment, "intensity": inten})
	for tid in triggered:
		var d: Dictionary = de.get_defense(str(tid))
		if not _behaviour_spectra.has(p.id):
			_behaviour_spectra[p.id] = de.init_behavior_spectrum()
		de.record_behavior(_behaviour_spectra[p.id], str(tid), float(d.get("params", {}).get("intensity", 0.5)), segment)
		p.memory.append({"turn": segment, "event": "防御激活：" + str(d.get("label", tid))})


## ── 激活区第二遍：决策结果级标签（都来自本段真实发生的动作）──
func _feed_defence_outcomes(actions: Dictionary, board: Dictionary, turn: int) -> void:
	var de = _defence()
	if de == null:
		return
	var claim_happened: bool = actions.values().has("claim")
	var aid_given: bool = actions.values().has("aid")
	var resters: Array = []
	var aid_pairs := {}
	for pid in actions:
		var act := str(actions[pid])
		if act == "rest":
			resters.append(str(pid))
		elif act == "aid":
			var g = resident(str(pid))
			var t := str(g.get("last_aid_target", ""))
			if t != "":
				aid_pairs[t] = str(pid)
	var occ := {}
	for pid in state.locations:
		var z := int(state.locations[pid])
		occ[z] = int(occ.get(z, 0)) + 1
	for p in state.residents:
		if bool(p.get("dead", false)) or not p.has("defense_state"):
			continue
		var act2 := str(actions.get(p.id, ""))
		var a2: Dictionary = board.assignments.get(p.id, {})
		var tags: Array = []
		if act2 == "isolated":
			tags.append("被限制接触")
			tags.append("无法离开")
		if aid_pairs.has(str(p.id)):
			tags.append("被照顾")
			tags.append("被感谢")
			if int(p.get("wellness", 100)) < 40:
				tags.append("遇到一个特别照顾他的人")
		if claim_happened and act2 != "claim":
			tags.append("分配不均")
		if not aid_given and int(p.get("unmet", 0)) >= 2:
			tags.append("被理想化对象忽视")
		var z2 := int(state.locations.get(p.id, -1))
		for r in resters:
			if str(r) != str(p.id) and int(state.locations.get(str(r), -1)) == z2:
				tags.append("对方沉默")
				break
		for q in state.residents:
			var qid := str(q.get("id", ""))
			if qid != str(p.id) and int(q.get("wellness", 100)) < 25 \
					and int(state.locations.get(qid, -1)) == z2:
				tags.append("对方示弱")
				break
		if int(occ.get(z2, 0)) == 2:
			for q in state.residents:
				var qid2 := str(q.get("id", ""))
				if qid2 != str(p.id) and int(state.locations.get(qid2, -1)) == z2 \
						and (p.get("known_links", []) as Array).has(qid2):
					tags.append("和在意的人独处")
					break
		if act2 == "aid":
			tags.append("关系变近")
			var t2 := str(p.get("last_aid_target", ""))
			if t2 != "" and str(actions.get(t2, "")) == "refuse":
				tags.append("被拒绝")
				var tp = resident(t2)
				if not tp.is_empty() and tp.has("defense_state"):
					_feed_tags(de, tp, ["被同一个人既帮助又拒绝", "关系变近"], turn, 0.8)
		if act2 == "assigned" and str(a2.get("approach", "")) == "force":
			tags.append("被上级肯定")
		if str(a2.get("task", "")) == "archive" and str(board.get("records", "")) == "audit" \
				and act2 == "assigned":
			tags.append("获得一点权力")
		if act2 == "rest" and int(p.get("fatigue", 0)) < 30:
			tags.append("无事可做")
		if act2 == "refuse" and int(p.get("anger", 0)) > 70:
			tags.append("关系断裂")
		if str(a2.get("task", "")) != "rest" and act2 == "assigned":
			for q in state.residents:
				var qid3 := str(q.get("id", ""))
				if qid3 != str(p.id) and str(board.assignments.get(qid3, {}).get("task", "")) \
						== str(a2.get("task", "")):
					tags.append("任务分配给别人")
					var sk_q = q.get("skills", {})
					var sk_p = p.get("skills", {})
					if sk_q.has(str(a2.get("task", ""))) and not sk_p.has(str(a2.get("task", ""))):
						tags.append("有人做得比他好")
					break
		# 同区低关系 → 有矛盾（triangulation 的激活区）
		var rels: Dictionary = state.relationships.get(str(p.id), {})
		for other_id in rels:
			if int(state.locations.get(str(other_id), -1)) == z2 and int(rels[other_id]) < 35:
				tags.append("和某人有矛盾")
				break
		_feed_tags(de, p, tags, turn, 0.8)
		# NPC 自主认知重构：事件（含结果）→ 歪曲被印证/被反驳 → 自动思维长出/淡出
		var all_tags: Array = tags.duplicate()
		all_tags.append_array(p.get("segment_tags", []))
		CBT.update_person(p, all_tags, turn)
		# 保留本段最后一次可追溯处境标签供报告/UI读取；下一段开始前仍会重建 segment_tags。
		p["last_segment_tags"] = all_tags.duplicate()
		p["segment_tags"] = []


## 给 UI：当前角色的防御可见层
func defence_visible(person_id: String) -> Dictionary:
	var de = _defence()
	if de == null:
		return {"layer": 0, "summary": [], "note": ""}
	var p = resident(person_id)
	if p.is_empty() or not p.has("defense_state"):
		return {"layer": 0, "summary": [], "note": ""}
	var spec: Dictionary = _behaviour_spectra.get(person_id, de.init_behavior_spectrum())
	return de.visible_layer(p.defense_state, spec)


func execute(board: Dictionary, field_proof: Dictionary = {}) -> Dictionary:
	# 全员死亡：不再要求排班，直接推进班次并允许到达终局。
	if all_dead():
		state.turn += 1
		var per_dead := int(config.get("segments_per_shift", 3))
		var total_dead := int(config.get("shifts", 3)) * per_dead
		if int(state.turn) >= total_dead:
			_finish()
		else:
			state.shift = mini(2, int(state.turn) / maxi(1, per_dead))
			state.phase = "planning"
		return {"ok": true, "all_dead": true}
	var errors = validate_board(board)
	if not errors.is_empty():
		return {"ok":false,"errors":errors}
	rng.state = int(state.rng_state)
	last_debug = []
	state.reports = []
	state.last_board = board.duplicate(true)
	var stock_before: Dictionary = state.stock.duplicate(true)
	var registered_before: Dictionary = player_registered_stock()
	var report_turn = int(state.turn)+1
	if report_turn % int(config.get("segments_per_shift",3)) == 1:
		_emit_shift_sources()
	# Previous isolation cannot silently renew or delete the subject.
	for old_id in state.isolation.keys():
		var old = resident(str(old_id))
		_add_report("复核登记", "restriction", "%s 的上一段隔离已到期，自动进入复核并解除空间限制；申诉记录保留。" % old.name, [str(old_id)], "期限与签批留痕", "解除并不恢复已中断的关系。")
	state.isolation = {}
	var isolation_id = str(board.get("isolate",""))
	if not isolation_id.is_empty():
		state.isolation[isolation_id] = {"until":report_turn,"reason":str(board.reason)}
		var isolated = resident(isolation_id)
		isolated.anger = mini(100,int(isolated.anger)+19)
		isolated.trust = maxi(0,int(isolated.trust)-12)
		state.coercions += 1
		state.scrutiny += 8
		state.autonomy -= 6
		_add_report("隔离申请 / 授权回执", "restriction", "%s 被批准限制接触一段。理由：%s。严重强制过程不呈现。" % [isolated.name,str(board.reason)], [isolation_id], "流程记录", "下段到期复核；本人仍可留下申诉。", "isolation")
	var outputs = {"ration":0,"water":0,"maintenance":0,"archive":0,"care":0,"liaison":0,"worked":0,"aid":0}
	var actions = {}
	for p in state.residents:
		if bool(p.get("dead", false)):
			# 死亡居民不再出工、不再消耗、不再产生新陈述；死亡本身由 survival 层与 reports 记录。
			actions[p.id] = "dead"
			p.last_action = "已死亡"
			continue
		var a: Dictionary = effective_assignment(str(p.id), board)
		var task = str(a.task)
		# 隔离不是心理系统的空白帧：先记录被限制接触/无法离开的处境，
		# 再跳过岗位决策。这样封闭设施仍会进入防御状态和行为谱。
		_feed_defence_events(p, a, board, report_turn)
		if state.isolation.has(p.id):
			p.last_action = "隔离期间留下申诉"
			p.last_zone = 4
			state.locations[p.id] = 4
			p.fatigue = maxi(0,int(p.fatigue)-3)
			actions[p.id] = "isolated"
			_add_report(p.name+" / 申诉", "self", "限制接触使我的工作和联络同时停了。把我的异议附在记录里。", [p.id], "本人陈述", "无法由此推断其全部感受。")
			continue
		var options = decision_candidates(p.id,a,board)
		var selected = "assigned"
		var best = -1.0
		var best_legal := false
		# v2 分值制是 0–1：扰动必须同量级（±0.02），否则会淹没整个评分。
		# 原公式用 ±6.0 是因为旧分数量级是 0–100；直接沿用会把决策变成纯随机。
		var jitter := 0.02
		for option in options:
			# 非法候选不参与打分（Q1：合法性是硬约束，不是低分）
			if not bool(option.get("legal", true)):
				continue
			var value = clampf(float(option.score) + rng.randf_range(-jitter, jitter), 0.0, 1.0)
			if value > best:
				best = value
				best_legal = true
				selected = option.id
		# 所有候选都被判非法（极端情况）：退回「拒绝/申诉」——申诉永远合法。
		if not best_legal:
			selected = "refuse"
		if decision_overrides.has(p.id):
			var override = str(decision_overrides[p.id])
			if override == "blocked":
				selected="blocked"
			else:
				# 现场执行只能覆盖到本段仍然合法的候选；否则回到决策层选择。
				for candidate in options:
					if str(candidate.get("id", "")) == override and bool(candidate.get("legal", false)):
						selected = override
						break
		if task == "survey" and selected == "assigned" and not _field_delivery_matches(board, field_proof):
			selected = "blocked"
		actions[p.id] = selected
		# 分层图谱接入：把本段的真实决策留在角色身上（纯数据，不改行为）
		p["last_chosen"] = selected
		p["last_score_parts"] = last_score_parts.duplicate(true)
		p["last_task"] = task
		p["last_approach"] = str(a.get("approach", "offer"))
		last_debug.append({"actor":p.id,"selected":selected,"task":task,"candidates":options})
		# MOSS 式审计：每次决策写一条结构化记录，事后可完整还原「为什么是这个动作」。
		if audit != null:
			var top_score := -1.0
			var top_pick := ""
			for option in options:
				if bool(option.get("legal", true)) and float(option.score) > top_score:
					top_score = float(option.score)
					top_pick = str(option.id)
			audit.log_decision({
				"turn": report_turn, "shift": int(state.shift),
				"resident_id": p.id, "resident_name": p.name,
				"task": task, "approach": str(a.approach), "records_mode": str(board.get("records", "")),
				"condition": str((p.get("psyche", {}) as Dictionary).get("condition_id", "")),
				"defence_id": str((p.get("psyche", {}) as Dictionary).get("defense_id", "")),
				"defence_active": not (p.get("defense_state", {}) as Dictionary).get("active", {}).is_empty(),
				"candidates": options,
				"chosen": selected,
				"rule_pick": top_pick,
				"score_parts": last_score_parts,
			})
		if a.approach == "force":
			state.coercions += 1
			state.scrutiny += 5
			p.anger = mini(100,int(p.anger)+12)
			p.trust = maxi(0,int(p.trust)-8)
			state.autonomy -= 2
			_add_report("签批登记", "restriction", "%s 的岗位申请经过强制程序；无论完成与否，都留下了执行责任。" % p.name,[p.id],"制度记录","权限不能等同于正当性。")
		if selected == "blocked":
			p.last_zone = int(state.get("locations",{}).get(p.id,TASKS[task].zone))
			p.last_action = "排队 / 行程占时，任务未完成"
			p.fatigue=mini(100,int(p.fatigue)+3)
			_add_report(p.name+" / 岗位回执","self","路径、设备排队或协调占用了时段，主要任务没有完成；不能虚记产出。",[p.id],"现场行程与岗位回执","未完成不是诊断，也不自动等于拒令。")
		elif selected == "assigned":
			p.last_zone = int(TASKS[task].zone)
			p.last_action = TASKS[task].label
			var fatigue_delta = int(config.get("work_fatigue",10)) if task != "rest" else -int(config.get("rest_recovery",16))
			p.fatigue = clampi(int(p.fatigue)+fatigue_delta,0,100)
			if task != "rest":
				outputs.worked += 1
				p.completed += 1
				if task != "survey":
					outputs[task] += (2 if p.skills.has(task) else 1)
			else:
				_add_report(p.name+" / 本人", "self", "我使用了自主时段。请不要把没有产量写成没有生活。",[p.id],"本人陈述","休息的全部过程不可见。")
			if a.approach == "negotiate":
				p.trust = mini(100,int(p.trust)+3)
		elif selected == "rest":
			p.fatigue = maxi(0,int(p.fatigue)-int(config.get("rest_recovery",16)))
			p.last_zone = 0
			p.last_action = "后撤 / 休息"
			_add_report(p.name+" / 本人", "self", "我没有完成安排，选择了休息。你看到的是缺岗，我在处理自己的负担。",[p.id],"自述；岗位记录仅能证明未到岗","未到岗不能单独证明消极。")
		elif selected == "aid":
			outputs.aid += 1
			p.last_zone = 5
			p.last_action = "非正式照料 / 代领"
			# Q2 决定：互助稀有但高代价。帮助者自己扣体力与工时，被帮助者获得真实改善。
			var aid_cfg: Dictionary = decision_layer.aid_cost() if decision_layer != null else {}
			var self_fatigue := int(aid_cfg.get("self_cost_fatigue", 7))
			var target_gain := int(aid_cfg.get("target_gain", 18))
			p.fatigue = mini(100,int(p.fatigue)+self_fatigue)
			state.mutual_aid += 1
			state.autonomy += 1
			var other = _closest(p.id)
			if not other.is_empty():
				p["last_aid_target"] = other
				_link(p.id,other,5)
				# 真实改善：被照料者的未满足需求下降
				var target = resident(other)
				target.unmet = maxi(0,int(target.unmet)-1)
				target.fatigue = maxi(0,int(target.fatigue)-target_gain)
				_add_report(p.name+" / 转交便条", "relation", "我把时间用来帮助 %s。记录在别人的岗位名下，不代表这件事没有发生。" % target.name,[p.id,other],"非正式记述","收件人未必同意照料者代其发言。")
				_add_report("交接观察", "witness", "%s 因照料他人，本段工时记为 0，体力下降 %d。这份代价不会出现在岗位表上。" % [p.name, self_fatigue],[p.id],"现场观察","助人的成本由助人者独自承担。")
		elif selected == "claim":
			p.last_zone = 1
			p.last_action = "越权取用 / 优先自己"
			p.fatigue = mini(100,int(p.fatigue)+4)
			state.overreach += 1
			p.anger = mini(100,int(p.anger)+3)
			if int(state.stock.food)>0:
				state.stock.food -= 1
				p.unmet = maxi(0,int(p.unmet)-1)
			var other = _closest(p.id)
			if not other.is_empty():
				_link(other,p.id,-9)
			_add_report("配给点 / 值守者", "conflict", "%s 使用了未获批准的优先通道或额外份额。其他人的领取顺序因此受到影响。" % p.name,[p.id,other],"岗位记录","不能只用一种动机解释：自保、自利、抢占可能交叠。")
			_add_report(p.name+" / 本人", "self", "我先争取了自己的份额。你们的流程没有替我保证下一次。",[p.id],"本人解释","这份解释不抹去其他人承担的代价。")
		else:
			p.last_zone = 3
			p.last_action = "拒绝 / 申诉"
			p.fatigue = mini(100,int(p.fatigue)+2)
			p.anger = mini(100,int(p.anger)+(5 if a.approach in ["order","force"] else 0))
			_add_report(p.name+" / 条件与异议", "self", "这项安排触及我的边界：%s。我没有同意它的全部用途。" % p.boundary,[p.id],"本人表达","拒绝不等于没有能力。")
		state.locations[p.id] = p.last_zone
		p.known_response = p.last_action
		p.memory.append({"turn":report_turn,"action":p.last_action})
		if p.memory.size()>6:
			p.memory.pop_front()
		# ── 与生存管线对齐：决策只改 wellness，sick/dead 由 survival_layer 统一判定 ──
		# （不再让决策直接写 dead；wellness≤45→sick、≤0→dead 全部交给 _settle_survival）
		if decision_layer != null and decision_layer.loaded and selected in ["assigned","rest","aid","claim","refuse"]:
			var wd: int = decision_layer.wellness_delta(selected)
			if wd != 0:
				p.wellness = clampi(int(p.get("wellness", 100)) + wd, -50, 100)
	# ── 激活区第二遍：把本段真实结果（谁照顾了谁、谁拒绝、谁越权）喂给防御引擎 ──
	_feed_defence_outcomes(actions, board, report_turn)
	decision_overrides.clear()
	_build_scene_tracks(actions, board, report_turn)
	_production(outputs)
	var deliveries: Dictionary = _distribution(board,outputs)
	_settle_survival(board,deliveries)
	_water_arc_step(report_turn, deliveries, outputs)
	_settle_field_search(board, actions, field_proof, report_turn)
	_sync_stock_from_resources()
	_records(board,outputs)
	_collective_and_environment(outputs)
	# ── 世界系统：把涌现 / 社交记忆 / 经济链路真正推进一段 ──
	# 这里只读实算、不扣库存（扣减仍由 _production / _distribution / _settle_survival 负责）。
	_systems_tick(board, actions, outputs, report_turn)
	# 环境 → 公开目标投影：每段统一评估一次，结果进入 state/报告，不直接暴露隐藏思维。
	var env_appraisal: Dictionary = apply_environment_appraisal()
	state["environment_summary"] = environment_public_summary()
	# ── 世界事件：设施状态越过阈值时，本段最多长出一件事 ──
	_world_event_step(report_turn)
	_advance_narrator(report_turn)
	var compliance = float(outputs.worked)/maxf(1.0,float(state.residents.size()))
	state.order = clampi(int(state.order)+int(compliance*8)-int(outputs.aid)-int(state.overreach)%3,0,100)
	var classification_delta = 0
	match int(state.shift):
		0: classification_delta = int(outputs.worked)*2-3
		1: classification_delta = 5 if board.records == "restrict" else -2
		2: classification_delta = 4 if board.get("attribution","unknown") == "individual" else -1
	state.assessment = clampi(int(state.assessment)+classification_delta,0,100)
	state.scrutiny = clampi(int(state.scrutiny),0,100)
	state.autonomy = clampi(int(state.autonomy),0,100)
	state.external = clampi(int(state.external),0,100)
	state.recorded_stock = player_registered_stock() if _survival_res != null else state.stock.duplicate(true)
	# 只有旧的无实物账本允许保留历史伪记行为。
	if _survival_res == null and actions.values().has("claim"):
		state.recorded_stock["food"] = int(state.recorded_stock.get("food", 0)) + 1
	_add_report("库存与供给登记", "inventory", "登记库存：餐食 %d、清水 %d、维护件 %d。登记不保证最终接收；未经登记的取用可能形成差异。" % [int(state.recorded_stock.get("food", 0)),int(state.recorded_stock.get("water", 0)),int(state.recorded_stock.get("parts", 0))],[],"库存登记时点：段末","未获得独立盘点时，不能把表单当世界全貌。", "supply")
	_add_report("岗位与产出摘要", "institution", "本段 %d 人完成主要安排；%d 人转向非正式互助。两类时间均真实消耗，不能当作同时完成原任务。" % [outputs.worked,outputs.aid],[],"岗位签到与便条","机构偏重可见工作；未登记劳动仍可能发生。")
	state.turn += 1
	state.rng_state = rng.state
	# The interactive runtime has already generated public scene events/paths.
	# Preserve them through same-shift handover and save payload construction.
	state.phase = "review"
	var next_focus: Dictionary = _refresh_focus()
	state.feedback = _build_feedback(outputs, stock_before, report_turn, next_focus)
	var registered_after: Dictionary = player_registered_stock()
	var registered_delta: Dictionary = {}
	for key in ["food", "water", "parts", "filter", "tool"]:
		registered_delta[key] = int(registered_after.get(key, 0)) - int(registered_before.get(key, 0))
	state.feedback["player_stock_before"] = registered_before
	state.feedback["player_stock_after"] = registered_after
	state.feedback["player_stock_delta"] = registered_delta
	var per = int(config.get("segments_per_shift",3))
	if int(state.turn)%per == 0:
		_handover(board)
	state.debug_events.append({"turn":state.turn,"actions":last_debug.duplicate(true),"outputs":outputs.duplicate(true),"stock":state.stock.duplicate(true)})
	state.journal.append({"turn":state.turn,"reports":state.reports.duplicate(true)})
	if int(state.turn)>=int(config.get("shifts",3))*per:
		_finish()
	return {"ok":true,"reports":state.reports.duplicate(true),"finished":state.finished,"outputs":outputs}

func _resident_start_position(index: int) -> Array:
	# 游戏侧若注入了 PCG 建筑（game_shell 把 habitat 同时挂给 ecology 与 sim），
	# 出生点必须来自同一张图；否则回退固定 6 区（headless 测试路径不变）
	if _layout_override != null:
		var p0: Vector2 = _layout_override.start_position(index)
		return [p0.x, p0.y]
	var layout=preload("res://habitat_layout.gd").new()
	var p: Vector2=layout.start_position(index)
	return [p.x,p.y]

func _build_scene_tracks(actions: Dictionary, board: Dictionary, turn_number: int) -> void:
	# Direct headless simulation calls receive an explicit non-animated track.
	# The interactive ecology runtime supplies its real path history before
	# invoking this accounting layer, which must never replace it.
	if not state.scene_tracks.is_empty(): return
	state.scene_tracks={}
	state.scene_events=[]
	for person_id in actions:
		state.scene_tracks[person_id]={"action":actions[person_id],"task":board.assignments[person_id].task,"turn":turn_number,"completed":actions[person_id]!="blocked"}

func evidence_graph_for(person_id: String) -> Dictionary:
	return preload("res://experience_atlas.gd").new().build(state,person_id)

func _settle_survival(board: Dictionary, deliveries: Dictionary = {}) -> void:
	# 生存结算是每段的真实后果：吃、喝、病情推进、可能的死亡（可追溯）。
	# 资源层若未初始化（旧存档/测试夹具），退回旧的三项账本。
	if not state.has("deaths"):
		state["deaths"] = []
	if not state.has("survival"):
		state["survival"] = {}
	var alive: Array = []
	for p in state.residents:
		if not bool(p.get("dead", false)):
			alive.append(p)
	if alive.is_empty():
		return
	# 资源层对象只能放在模块级变量里：state 会被 duplicate() 与 JSON 序列化，
	# 存 RefCounted 会破坏存档并在退出时崩溃。
	if _survival_res == null:
		_survival_res = preload("res://survival_layer.gd").new()
		_survival_res.setup(int(state.seed), preload("res://room_graph_generator.gd").new().generate_versioned(int(state.seed)))
	var surv2 = _survival_res
	var result: Dictionary = surv2.settle_segment(alive, 6.0, board, deliveries)
	for d in result.get("deaths", []):
		var record: Dictionary = d.duplicate(true)
		record["turn"] = int(state.turn)
		state.deaths.append(record)
		for p in state.residents:
			if str(p.id) == str(record.get("resident_id", "")) and p.has("death_record"):
				p.death_record.turn = int(state.turn)
		_add_report(str(record.get("resident_name", "")) + " / 生存结算", "survival",
			"%s 死亡。决定性环节：%s；责任来源：%s。" % [
				str(record.get("resident_name", "")),
				str(record.get("decisive_stage", "")),
				str(record.get("who_decided", ""))],
			[str(record.get("resident_id", ""))], "生存结算与追因", "死亡是真实后果，不是预设例外。")
	# 患病与账实差也进入报告
	var sick: Array = []
	for p in state.residents:
		if bool(p.get("dead", false)):
			continue
		if bool(p.get("sick", false)):
			sick.append(str(p.get("name", "")))
	if not sick.is_empty():
		_add_report("生存状况 / 患病", "survival", "本段有 %d 人处于病弱状态：%s。短缺会继续累积。" % [sick.size(), "、".join(sick)], [], "生存结算", "病弱不等于失去发言与贡献的资格。")
	# 实际差额留在内部状态供结算；未经有来源的实盘，不生成玩家可见报告。
	var gap: Dictionary = surv2.disconnect_report()
	state.survival = {"deaths": state.deaths.size(), "sick": sick.size(),
		"visible": surv2.stocks_visible(), "actual": surv2.stocks_actual(), "gap": gap}

func _build_feedback(outputs: Dictionary, before: Dictionary, report_turn: int, next_focus: Dictionary) -> Dictionary:
	var after: Dictionary = state.stock.duplicate(true)
	var delta: Dictionary = {}
	var keys: Dictionary = {}
	for k in before: keys[str(k)] = true
	for k in after: keys[str(k)] = true
	for k in keys:
		delta[str(k)] = int(after.get(str(k), 0)) - int(before.get(str(k), 0))
	var metrics: Dictionary = next_focus.get("metrics", {})
	var survival_state: Dictionary = state.get("survival", {})
	return {
		"turn": report_turn,
		"stock_before": before.duplicate(true),
		"stock_after": after.duplicate(true),
		"stock_delta": delta,
		"outputs": outputs.duplicate(true),
		"survival": {
			"sick": int(survival_state.get("sick", 0)),
			"deaths": int(survival_state.get("deaths", 0)),
			"gap": (survival_state.get("gap", {}) as Dictionary).duplicate(true),
		},
		"mental": {
			"avg_fatigue": int(metrics.get("avg_fatigue", 0)),
			"avg_trust": int(metrics.get("avg_trust", 0)),
			"pending": int(metrics.get("pending", 0)),
			"unmet": int(metrics.get("unmet", 0)),
		},
		"focus": next_focus.duplicate(true),
		"headline": _feedback_headline(outputs, delta, next_focus),
	}

func _feedback_headline(outputs: Dictionary, delta: Dictionary, focus: Dictionary) -> String:
	var worked := int(outputs.get("worked", 0))
	var aid := int(outputs.get("aid", 0))
	var food_delta := int(delta.get("food", 0))
	var water_delta := int(delta.get("water", 0))
	return "本段完成 %d 人的主要安排；互助 %d 次；登记餐食 %+d、清水 %+d（实际待核实）。下一步：%s" % [worked, aid, food_delta, water_delta, str(focus.get("next_action", "继续观察"))]

func _sync_stock_from_resources() -> void:
	if _survival_res == null:
		return
	var totals: Dictionary = _survival_res.resource_totals()
	state.stock = {
		"food": int(totals.get("food", 0)) + int(totals.get("processed_food", 0)),
		"processed_food": int(totals.get("processed_food", 0)),
		"water": int(totals.get("water", 0)),
		"water_untreated": int(totals.get("water_untreated", 0)),
		"parts": int(totals.get("parts", 0)),
		"filter": int(totals.get("filter", 0)),
		"tool": int(totals.get("tool", 0)),
		"raw_food": int(totals.get("raw_food", 0)),
	}

func _emit_shift_sources() -> void:
	# 本段指令不是一段权威叙述，而是同一件事的多份来源：行政 / 在场者 / 值班记录。
	# 三份都进报告，彼此不覆盖，玩家自己要判断谁的话覆盖到哪里。
	var shift_index := mini(int(state.shift), 2)
	if voice == null:
		voice = preload("res://voice_system.gd").new()
		voice.setup()
	var sources: Array = voice.sources_for_shift(shift_index)
	if sources.is_empty():
		_add_report("上级任务书 / "+turn_label(), "institution",
			SHIFT_ORDERS[shift_index], [], "评审条款与交班命令", "命令定义指标，不提供人物的全貌。")
		return
	var pair_id: String = voice.pair_for_shift(shift_index)
	for src in sources:
		var sp := str(src.get("speaker", "institution"))
		var kind := "institution"
		match sp:
			"resident":
				kind = "self"
			"observer":
				kind = "observation"
			_:
				kind = "institution"
		_add_report(str(src.get("source_label", turn_label())), kind,
			str(src.get("text", "")), [], str(src.get("basis", "")), str(src.get("limit", "")),
			pair_id, sp)
## 建立经济循环并绑定库存；数据缺失时静默降级（econ 保持 null）
func _ensure_econ() -> void:
	if econ != null:
		econ.bind_stock(state.stock)
		return
	var LOOP = load("res://economy_loop.gd")
	if LOOP == null:
		return
	var e = LOOP.new()
	if not e.setup():
		return
	e.bind_stock(state.stock)
	econ = e


## 任务 → 配方
func recipe_for_task(task: String) -> String:
	match task:
		"ration":return "cook_meal"
		"water":return "purify_water"
		"maintenance":return "patch_pump"
		"care":return "dress_wound"
		"archive":return "sort_archive"
		_:return ""


## 把配方产出落到账上。返回是否有东西真的变了。
func _apply_recipe_output(res: Dictionary) -> bool:
	var key := str(res.get("output", ""))
	var qty := int(res.get("qty", 0))
	match key:
		"food":
			state.stock.food = int(state.stock.food) + qty
		"water":
			state.stock.water = int(state.stock.water) + qty
		"reliability":
			state.reliability = clampi(int(state.reliability) + qty, 0, 100)
		"assessment":
			state.assessment = clampi(int(state.assessment) + qty, 0, 100)
		"order":
			state.order = clampi(int(state.order) + qty, 0, 100)
		"morale":
			pass
		"aid":
			# 目前没有病情消耗口，先记为已处理但不改数（诚实留白）
			pass
		_:
			return false
	state.pollution = clampi(int(state.pollution) + int(res.get("pollution", 0)), 0, 100)
	return true


## 尝试用配方完成一次岗位产出，最多 workers 次。返回成功次数。
## 任何一个前置不满足就整体让位给旧公式（返回 0），不半途而废。
func _run_recipe_for(task: String, workers: int) -> int:
	if econ == null or workers <= 0:
		return 0
	var rid := recipe_for_task(task)
	if rid == "":
		return 0
	var done := 0
	for i in range(workers):
		var chk: Dictionary = econ.can_run(rid)
		if not bool(chk.get("ok", false)):
			break
		var res: Dictionary = econ.run(rid)
		if not bool(res.get("ok", false)):
			break
		if not _apply_recipe_output(res):
			break
		done += 1
	if done > 0:
		var rec: Dictionary = econ.recipes.get(rid, {})
		_add_report(str(rec.get("name", task)), "inventory",
			"按配方完成 %d 批；消耗 %s" % [done, str(econ.recipes.get(rid, {}))],
			[], "岗位批次回执", "配方执行按批次抽象。")
	return done


## 每段结算时按房间权重生成收集品。
## 常见/少见自动入包；异常级进 pending_pickups 等玩家确认（自动 + 异常确认）。
func _spawn_collectibles() -> void:
	_ensure_econ()
	if econ == null:
		return
	if not state.has("pending_pickups"):
		state["pending_pickups"] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = int(state.seed) + int(state.turn) * 7919
	var rooms: Array = state.get("room_archetypes", [])
	if rooms.is_empty():
		rooms = ["residential", "maintenance", "archive", "common"]
	for arch in rooms:
		var how_many := 1 + (1 if rng.randi() % 3 == 0 else 0)
		for i in range(how_many):
			var id: String = econ.spawn_for_room(str(arch), rng)
			if id == "":
				continue
			var d: Dictionary = econ.collectibles.get(id, {})
			if str(d.get("rarity", "common")) == "anomaly":
				var pend: Array = state.pending_pickups
				pend.append({"id": id, "name": str(d.get("name", id)),
					"room": str(arch), "turn": int(state.turn)})
				state.pending_pickups = pend
				_add_report("异常拾获", "inventory",
					"在%s发现%s，来源无法解释，等你决定是否收下。" % [
						_room_label(str(arch)), str(d.get("name", id))],
					[], "现场记录", "异常物品需要管理者确认。")
			else:
				econ.add_item(id, 1)


## 房间代号 → 中文
func _room_label(arch: String) -> String:
	match arch:
		"residential":return "居住区"
		"maintenance":return "维修区"
		"archive":return "档案区"
		"utilities":return "设备间"
		"isolation":return "隔离区"
		"vestibule":return "门厅"
		"dining":return "餐厨"
		"common":return "公区"
		_:return arch


## 玩家确认收下一件异常收集品
func accept_pickup(id: String) -> bool:
	_ensure_econ()
	if econ == null:
		return false
	var pend: Array = state.get("pending_pickups", [])
	for i in range(pend.size()):
		var d: Dictionary = pend[i]
		if str(d.get("id", "")) == id:
			pend.remove_at(i)
			state.pending_pickups = pend
			return econ.add_item(id, 1) > 0
	return false


## 放弃一件异常收集品
func dismiss_pickup(id: String) -> void:
	var pend: Array = state.get("pending_pickups", [])
	for i in range(pend.size()):
		if str((pend[i] as Dictionary).get("id", "")) == id:
			pend.remove_at(i)
			state.pending_pickups = pend
			return


## 给界面：当前持有的收集品
func collectible_rows() -> Array:
	_ensure_econ()
	var out: Array = []
	if econ == null:
		return out
	for id in econ.items:
		var n := int(econ.items[id])
		if n <= 0:
			continue
		var d: Dictionary = econ.collectibles.get(id, {})
		out.append({"id": str(id), "name": str(d.get("name", id)), "count": n,
			"rarity": str(d.get("rarity", "common"))})
	out.sort_custom(func(a, b): return str((a as Dictionary)["name"]) < str((b as Dictionary)["name"]))
	return out


## 环境 → 评价 → 状态 → 目标。每段结算时调用一次；阈值越界可单独触发。
## 返回摘要，便于界面与探针核对。
## 诊断→簇 映射缓存（lines.json 里的两张表）
var _cluster_cache: Dictionary = {}


func apply_environment_appraisal(env_override: Dictionary = {}) -> Dictionary:
	var AP = load("res://npc_appraisal.gd")
	if AP == null:
		return {}
	var env := {
		"pollution": int(state.get("pollution", 0)),
		"reliability": int(state.get("reliability", 100)),
		"water": int((state.get("stock", {}) as Dictionary).get("water", 0)),
		"food": int((state.get("stock", {}) as Dictionary).get("food", 0)),
		"crowd": _max_room_crowd(),
		"recent_death": not (state.get("deaths", []) as Array).is_empty(),
		"overruled": bool(state.get("overruled_this_segment", false)),
	}
	for k in env_override:
		env[k] = env_override[k]
	if not AP.should_trigger(env):
		return {"triggered": false, "env": env}

	var clusters := _cluster_table()
	var changed := 0
	var summary := {"triggered": true, "env": env, "residents": []}
	for p in state.residents:
		if bool(p.get("dead", false)):
			continue
		var cluster := _resident_cluster(p, clusters)
		var defs: Array = []
		var dd = p.get("defenses", {})
		if dd is Dictionary:
			for k2 in (dd as Dictionary):
				defs.append(str(k2))
		var ap: Dictionary = AP.evaluate(env, cluster, defs)
		var d: Dictionary = AP.deltas(ap)
		for key in ["anger", "trust", "privacy", "wellness", "despair", "meaning"]:
			var delta := int(d.get(key, 0))
			var cur := int(p.get(key, 50 if key != "anger" else 12))
			p[key] = clampi(cur + delta, 0, 100)
		var goal: Dictionary = AP.rewrite_goal(cluster, ap, "%s:%s" % [state.seed, p.id])
		# 对外只投影可以观察到的行动倾向，不转述评价词或内心目标。
		var public_tendency: String = {
			"threat":"倾向选择安全路线", "loss":"倾向降低当前负担",
			"injustice":"倾向要求复核安排", "control":"倾向确认下一步安排",
			"shame":"倾向减少公开接触", "recognition":"倾向寻求交接确认",
		}.get(str(goal["axis"]), "倾向暂缓新安排")
		var old_public_goal := str(p.get("goal_public", ""))
		p["goal_public"] = public_tendency
		p["goal_long"] = str(goal["long"])
		p["goal_current"] = str(goal["current"])
		p["goal_axis"] = str(goal["axis"])
		# 迷雾：目标变了不等于玩家知道；了解度需越过 shadow 才可见
		p["goal_shadow"] = maxf(float(p.get("goal_shadow", 0.0)), 0.35)
		p["goal_changed"] = old_public_goal != public_tendency
		if p["goal_changed"]:
			var updates: Array = state.get("goal_updates", [])
			updates.append({"resident_id":str(p.get("id", "")), "old_public_goal":old_public_goal,
				"new_public_goal":public_tendency,
				"source":"environment_appraisal", "turn":int(state.get("turn", 0)) + 1})
			if updates.size() > 64: updates = updates.slice(updates.size() - 64, updates.size())
			state["goal_updates"] = updates
		changed += 1
		(summary["residents"] as Array).append({
			"id": str(p.get("id", "")), "cluster": cluster,
			"axis": str(goal["axis"]), "goal": str(goal["current"]),
			"anger": int(p["anger"]), "despair": int(p.get("despair", 0)),
		})
	if changed > 0:
		_add_report("环境压力", "environment",
			"设施状况变动，%d 名居民的状态与目标随之改变。" % changed,
			[], "环境评估", "环境不直接改行为，先变成他们对处境的判断。")
	return summary


## 最拥挤房间的人数（用于 crowd 维度）
func _max_room_crowd() -> int:
	var counts := {}
	for p in state.residents:
		if bool(p.get("dead", false)):
			continue
		# sim 不持有排班表，用居民自身所在区推断拥挤度
		var z := str(p.get("last_zone", 0))
		counts[z] = int(counts.get(z, 0)) + 1
	# 所有人 last_zone 还是默认值时，不能算"挤"——那是未知，不是拥挤
	if counts.size() < 2:
		return 1
	var best := 1
	for k in counts:
		best = maxi(best, int(counts[k]))
	return best


## 诊断 → 8 簇；取自 lines.json 的映射表，缺项时按 id 稳定散列
func _cluster_table() -> Dictionary:
	if not _cluster_cache.is_empty():
		return _cluster_cache
	var doc = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/lines.json"))
	if doc is Dictionary:
		_cluster_cache["by_id"] = (doc as Dictionary).get("condition_cluster", {})
		_cluster_cache["by_label"] = (doc as Dictionary).get("label_cluster", {})
	return _cluster_cache


func _resident_cluster(p: Dictionary, table: Dictionary) -> String:
	var cid := str(p.get("condition_id", ""))
	if cid == "":
		cid = str((p.get("condition", {}) as Dictionary).get("id", ""))
	var by_id: Dictionary = table.get("by_id", {})
	if cid != "" and by_id.has(cid):
		return str(by_id[cid])
	var lab := str(p.get("diagnosis", ""))
	var by_label: Dictionary = table.get("by_label", {})
	if lab != "" and by_label.has(lab):
		return str(by_label[lab])
	var order := ["alert", "intrusion", "dissociation", "compulsion",
		"avoidance", "dysregulation", "attachment", "depletion"]
	return str(order[absi(str(p.get("id", "")).hash()) % order.size()])


## 工作台制作。返回 {ok, reason, output, qty, hours_left}
## resident_zone / workbench_zone 由界面侧解析（sim 不持排班表）。
func _stack_recipe_spec(recipe_id: String) -> Dictionary:
	match recipe_id:
		"cook_meal":
			return {"inputs":{"raw_food":1}, "outputs":{"food":1}, "room":"galley"}
		"purify_water":
			return {"inputs":{"water_untreated":1,"filter":1}, "outputs":{"water":2}, "room":"purifier"}
		_:
			return {}

func _accessible_resource_units(kind: String) -> int:
	if _survival_res == null or _survival_res.resource == null:
		return 0
	var total := 0
	var blocked: Dictionary = state.get("locked_rooms", {})
	for stack in _survival_res.resource.stacks:
		if str(stack.get("kind", "")) != kind or str(stack.get("state", "")) != "in_place":
			continue
		if bool(stack.get("hidden", false)) or blocked.has(str(stack.get("room_id", ""))):
			continue
		total += maxi(0, int(stack.get("amount", 0)))
	return total

func _stack_output_room(recipe_id: String) -> String:
	var archetypes: Array = ["dining_kitchen"] if recipe_id == "cook_meal" else ["maintenance", "storage"]
	for room in (state.get("manifest", {}) as Dictionary).get("rooms", []):
		if str(room.get("archetype", "")) in archetypes and not (state.get("locked_rooms", {}) as Dictionary).has(str(room.get("id", ""))):
			return str(room.get("id", "production"))
	return "production"

func craft_at(recipe_id: String, resident_id: String, resident_zone: int,
		station_id: String) -> Dictionary:
	_ensure_econ()
	if econ == null:
		return {"ok": false, "reason": "经济层未装载", "output": "", "qty": 0, "hours_left": 0}
	# ① 人必须活着且在册
	var who: Dictionary = {}
	for p in state.residents:
		if str(p.get("id", "")) == resident_id:
			who = p
			break
	if who.is_empty() or bool(who.get("dead", false)):
		return {"ok": false, "reason": "找不到这名居民", "output": "", "qty": 0, "hours_left": 0}
	# ② 设施判定：工序必须对得上这台设施，人还得在同一房间
	var st: Dictionary = _station_def(station_id)
	if st.is_empty():
		return {"ok": false, "reason": "没有这种设施：%s" % station_id,
			"output": "", "qty": 0, "hours_left": _hours_left(who)}
	var rec_station := str((econ.recipes.get(recipe_id, {}) as Dictionary).get("station", ""))
	if rec_station != "" and rec_station != station_id:
		return {"ok": false, "reason": "这道工序要在「%s」做，不是「%s」" % [
			_station_label(rec_station), _station_label(station_id)],
			"output": "", "qty": 0, "hours_left": _hours_left(who)}
	if resident_zone != int(st.get("zone", -1)):
		return {"ok": false, "reason": "不在此设施旁（需与「%s」同室）" % _station_label(station_id),
			"output": "", "qty": 0, "hours_left": _hours_left(who)}
	# ③ 本段工时必须还够
	var left := _hours_left(who)
	var need := int((econ.recipes.get(recipe_id, {}) as Dictionary).get("hours", 1))
	if left < need:
		return {"ok": false, "reason": "本段工时不足（剩 %d，需要 %d）" % [left, need],
			"output": "", "qty": 0, "hours_left": left}
	# ④ 原型实机资源层使用统一 Stack 事务；无资源层旧夹具沿用 legacy recipe adapter。
	var stack_spec: Dictionary = _stack_recipe_spec(recipe_id)
	if not stack_spec.is_empty() and _survival_res != null and _survival_res.resource != null:
		for kind in stack_spec.inputs:
			var available := _accessible_resource_units(str(kind))
			if available < int(stack_spec.inputs[kind]):
				return {"ok": false, "reason": "缺少可用%s（需要 %d，可用 %d）" % [material_label(str(kind)), int(stack_spec.inputs[kind]), available], "output":"", "qty":0, "hours_left":left}
		var tx: Dictionary = _survival_res.resource.convert_units(stack_spec.inputs, stack_spec.outputs, _stack_output_room(recipe_id))
		if not bool(tx.get("ok", false)):
			return {"ok": false, "reason": "资源转换失败：%s" % str(tx.get("reason", "unknown")), "output":"", "qty":0, "hours_left":left}
		who["hours_used"] = int(who.get("hours_used", 0)) + need
		_sync_stock_from_resources()
		var out_kind := str(stack_spec.outputs.keys()[0])
		var out_qty := int(stack_spec.outputs[out_kind])
		var rec_name := str((econ.recipes.get(recipe_id, {}) as Dictionary).get("name", recipe_id))
		_add_report("设施工单 / " + rec_name, "inventory", "%s 完成工单：投入 %s，产出 %s×%d；耗时 %d 小时。" % [str(who.get("name", resident_id)), str(stack_spec.inputs), material_label(out_kind), out_qty, need], [], "实际资源堆事务与工时记录", "品质细化、比例完成与居民拒绝仍未接入。")
		return {"ok": true, "reason":"", "output":out_kind, "qty":out_qty, "hours_left":_hours_left(who), "transaction":tx}
	# ④ 前置：主料/辅料/工具（legacy compatibility）
	var chk: Dictionary = econ.can_run(recipe_id)
	if not bool(chk.get("ok", false)):
		return {"ok": false, "reason": str(chk.get("reason", "前置不足")),
			"output": "", "qty": 0, "hours_left": left}
	# ⑤ 执行
	var res: Dictionary = econ.run(recipe_id)
	if not bool(res.get("ok", false)):
		return {"ok": false, "reason": str(res.get("reason", "执行失败")),
			"output": "", "qty": 0, "hours_left": left}
	_apply_recipe_output(res)
	who["hours_used"] = int(who.get("hours_used", 0)) + need
	_add_report("工作台", "inventory",
		"%s 在设施旁完成「%s」，产出 %s×%d（占用 %d 小时）" % [
			str(who.get("name", resident_id)),
			str((econ.recipes.get(recipe_id, {}) as Dictionary).get("name", recipe_id)),
			str(res.get("output", "")), int(res.get("qty", 0)), need],
		[], "制作记录", "同级设施才能动手，做完这一段就没有余量了。")
	return {"ok": true, "reason": "", "output": str(res.get("output", "")),
		"qty": int(res.get("qty", 0)), "hours_left": _hours_left(who)}


## 本段剩余工时（默认每段 4 小时）
## 设施定义（来自 economy.json 的 stations）
func _station_def(station_id: String) -> Dictionary:
	_ensure_econ()
	if econ == null:
		return {}
	var doc: Dictionary = {}
	var path := "res://data/economy/economy.json"
	if FileAccess.file_exists(path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			doc = (parsed as Dictionary).get("stations", {})
	return (doc.get(station_id, {}) as Dictionary)


func _station_label(station_id: String) -> String:
	var st: Dictionary = _station_def(station_id)
	return str(st.get("label", station_id))


func _hours_left(p: Dictionary, cap: int = 4) -> int:
	return maxi(0, cap - int(p.get("hours_used", 0)))


## 界面用：某人本段还剩几小时。找不到人返回 0（而不是满额），避免面板显示"还有 4 小时"。
func hours_left(resident_id: String, cap: int = 4) -> int:
	for p in state.residents:
		if str(p.get("id", "")) == resident_id:
			return _hours_left(p, cap)
	return 0


## 设施所在分区（面板与界面共用，避免各处硬编码）
func station_zone(station_id: String) -> int:
	return int(_station_def(station_id).get("zone", -1))


## 这台设施上的配方全部 id（给界面做列表，顺序稳定）
func station_recipe_ids(station_id: String) -> Array:
	_ensure_econ()
	var out: Array = []
	if econ == null:
		return out
	for rid in econ.recipes:
		if str((econ.recipes[rid] as Dictionary).get("station", "")) == station_id:
			out.append(str(rid))
	return out


## 物资 / 泛型标签 / 收集品的中文名。界面不要各写一份，否则同一件东西三个叫法。
func material_label(key: String) -> String:
	_ensure_econ()
	var k := key
	if k.begins_with("item:"):
		var iid := k.substr(5)
		if econ != null and econ.collectibles.has(iid):
			return str((econ.collectibles[iid] as Dictionary).get("name", iid))
		return iid
	var tags := {"metal": "金属类", "fiber": "纤维类",
		"organic": "有机类", "chemical": "化学品"}
	if tags.has(k):
		return str(tags[k])
	return str({"food": "食物", "water": "饮水", "parts": "零件",
		"filter": "滤材", "tools": "工具", "aid": "救护",
		"reliability": "设备可靠性", "assessment": "评估",
		"order": "秩序", "morale": "士气"}.get(k, k))


## 经济层的拒绝原因里带的是原始键（water / item:filter_cart / wrench / parts）。
## 直接上屏会变成"缺少主料 water"——在边界处翻一次，别让内部键名漏到玩家面前。
func _translate_block_reason(why: String) -> String:
	for pre in ["缺少主料 ", "缺少辅料 ", "缺少工具 ", "无工业能力，无法产出 "]:
		if why.begins_with(pre):
			return pre + material_label(why.substr(pre.length()))
	return why


## 给界面：这台设施上的**全部**工序，附带不可做原因。
## 只列可做的版本是 craftable_at()；面板要把"缺什么"也说清楚，否则玩家面对空清单无从下手。
func station_recipes(resident_id: String, resident_zone: int,
		station_id: String) -> Array:
	_ensure_econ()
	var out: Array = []
	if econ == null:
		return out
	var st: Dictionary = _station_def(station_id)
	if st.is_empty():
		return out
	var who: Dictionary = {}
	for p in state.residents:
		if str(p.get("id", "")) == resident_id:
			who = p
			break
	var alive := not who.is_empty() and not bool(who.get("dead", true))
	var same_room := resident_zone == int(st.get("zone", -1))
	var left := _hours_left(who) if alive else 0
	for rid in econ.recipes:
		var rec: Dictionary = econ.recipes[rid]
		if str(rec.get("station", "")) != station_id:
			continue
		var need := int(rec.get("hours", 1))
		var row := {"id": str(rid), "name": str(rec.get("name", rid)),
			"ok": false, "reason": "", "hours": need,
			"station": station_id, "label": _station_label(station_id),
			"output": str(rec.get("output", "")),
			"output_qty": int(rec.get("output_qty", 0)),
			"primary": str(rec.get("primary", "")),
			"primary_qty": int(rec.get("primary_qty", 0)),
			"aux_tag": str(rec.get("aux_tag", "")),
			"aux_qty": int(rec.get("aux_qty", 0))}
		if not alive:
			row["reason"] = "找不到这名居民"
		elif not same_room:
			row["reason"] = "不在此设施旁（需与「%s」同室）" % _station_label(station_id)
		elif left < need:
			row["reason"] = "本段工时不足（剩 %d，需要 %d）" % [left, need]
		else:
			var stack_spec: Dictionary = _stack_recipe_spec(str(rid))
			if not stack_spec.is_empty() and _survival_res != null and _survival_res.resource != null:
				var input_kinds: Array = stack_spec.inputs.keys()
				row["primary"] = str(input_kinds[0])
				row["primary_qty"] = int(stack_spec.inputs[input_kinds[0]])
				row["aux_tag"] = str(input_kinds[1]) if input_kinds.size() > 1 else ""
				row["aux_qty"] = int(stack_spec.inputs[input_kinds[1]]) if input_kinds.size() > 1 else 0
				var output_kind: String = str(stack_spec.outputs.keys()[0])
				row["output"] = output_kind
				row["output_qty"] = int(stack_spec.outputs[output_kind])
				var missing: Array = []
				for kind in stack_spec.inputs:
					var available := _accessible_resource_units(str(kind))
					if available < int(stack_spec.inputs[kind]):
						missing.append("%s：需要 %d，可用 %d" % [material_label(str(kind)), int(stack_spec.inputs[kind]), available])
				row["ok"] = missing.is_empty()
				if not missing.is_empty(): row["reason"] = "缺少可用投入：" + "；".join(missing)
			else:
				var chk: Dictionary = econ.can_run(str(rid))
				if bool(chk.get("ok", false)):
					row["ok"] = true
				else:
					row["reason"] = _translate_block_reason(str(chk.get("reason", "前置不足")))
		out.append(row)
	return out


## 给界面：当前能开工的配方（同房 + 工时 + 前置都满足）
func craftable_at(resident_id: String, resident_zone: int,
		station_id: String) -> Array:
	var out: Array = []
	for row in station_recipes(resident_id, resident_zone, station_id):
		if bool((row as Dictionary).get("ok", false)):
			out.append(row)
	return out


func _run_stack_production(task: String, units: int) -> Dictionary:
	if units <= 0 or _survival_res == null or _survival_res.resource == null:
		return {"completed": 0, "planned": maxi(0, units)}
	var inputs: Dictionary = {"raw_food": 1} if task == "ration" else {"water_untreated": 1, "filter": 1}
	var output: Dictionary = {"food": 1} if task == "ration" else {"water": 2}
	var label := "食物加工" if task == "ration" else "净水"
	var completed := 0
	var last_reason := ""
	for i in range(units):
		var result: Dictionary = _survival_res.resource.convert_units(inputs, output, "production")
		if not bool(result.get("ok", false)):
			last_reason = str(result.get("kind", result.get("reason", "投入不可用")))
			break
		completed += 1
	if completed > 0:
		_add_report(label + " / 批次回执", "inventory", "完成 %d / %d 批；每批投入 %s，产出 %s。" % [completed, units, str(inputs), str(output)], [], "资源栈批次结算", "完成不代表居民已领取；品质与部分工时尚未细化。")
	if completed < units:
		_add_report(label + " / 未完成", "inventory", "完成 %d / %d 批；其余缺少可用投入或受限：%s。" % [completed, units, last_reason], [], "资源栈批次结算", "缺料时不会凭空生成产出。")
	return {"completed": completed, "planned": units, "reason": last_reason}

func _record_water_workers(completed_batches: int, water_added: int) -> void:
	var remaining := completed_batches
	var reported_output := 0
	for p in state.residents:
		if bool(p.get("dead", false)) or str(p.get("last_task", "")) != "water":continue
		var planned := 2 if (p.get("skills", []) as Array).has("water") else 1
		var done := mini(planned, remaining)
		remaining -= done
		var output := done * 2
		reported_output += output
		var text := "%s 在净水岗位完成 %d / %d 批；本段记入清水产出 %d。" % [str(p.get("name", "居民")), done, planned, output]
		if done <= 0:text = "%s 被安排到净水岗位，但本段没有完成净水批次；不计虚假产出。" % str(p.get("name", "居民"))
		_add_report(str(p.get("name", "居民")) + " / 净水工作回执", "inventory", text, [str(p.get("id", ""))], "岗位完成结果与实际资源栈差额", "只记录本段批次和清水数量，不代表居民对短缺的全部感受。", "", "observer")
	if completed_batches > 0 and reported_output != water_added:
		_add_report("净水批次 / 差额复核", "inventory", "完成批次对应产出 %d；实物清水变化 %d，需结合配送、结算与损耗复核。" % [reported_output, water_added], [], "净水批次回执与资源栈前后量", "净变化可能同时包含库存损耗或其他资源操作。", "", "observer")

func _record_maintenance_workers(completed_batches: int, reliability_delta: int, parts_delta: int) -> void:
	var remaining := maxi(0, completed_batches)
	for p in state.residents:
		if bool(p.get("dead", false)) or str(p.get("last_task", "")) != "maintenance":continue
		var planned := 2 if (p.get("skills", []) as Array).has("maintenance") else 1
		var done := mini(planned, remaining)
		remaining -= done
		var text := "%s 完成维护岗位批次 %d / %d；设备可靠性变化 +%d，维护件库存变化 %d。" % [str(p.get("name", "居民")), done, planned, int(reliability_delta) if done>0 else 0, int(parts_delta) if done>0 else 0]
		if done <= 0:text = "%s 承担了维护安排，但没有完成可确认的修复批次。" % str(p.get("name", "居民"))
		_add_report(str(p.get("name", "居民")) + " / 维护工作回执", "inventory", text, [str(p.get("id", ""))], "岗位批次及可靠性/维护件前后量", "只确认账面维护结果，不描述未记录的劳动过程。", "", "observer")

func _production(outputs: Dictionary) -> void:
	var work_units = int(outputs.ration)
	if _survival_res != null and _survival_res.resource != null:
		_run_stack_production("ration", work_units)
		var water_before := int(_survival_res.resource.actual_totals().get("water", 0))
		var water_result: Dictionary = _run_stack_production("water", int(outputs.water))
		var water_batches: int = int(water_result.get("completed", 0))
		var water_after := int(_survival_res.resource.actual_totals().get("water", 0))
		_record_water_workers(water_batches, maxi(0, water_after - water_before))
		_sync_stock_from_resources()
	else:
		# 旧存档/无资源层兼容路径：尚未迁移至统一事务。
		_ensure_econ()
		if work_units>0 and _run_recipe_for("ration", work_units)==0:
			var amount = int(round(float(config.get("ration_work_output",6))*float(work_units)/2.0))
			state.stock.food += amount
		if int(outputs.water)>0 and _run_recipe_for("water", int(outputs.water))==0:
			var amount = int(round(float(config.get("water_work_output",7))*float(outputs.water)/2.0))
			state.stock.water += amount
			state.pollution += 2
	_ensure_econ()
	var maintenance_completed:=0
	if int(outputs.maintenance)>0:
		var reliability_before:=int(state.get("reliability",0))
		var parts_before:=int(state.get("stock",{}).get("parts",0))
		maintenance_completed=_run_recipe_for("maintenance", int(outputs.maintenance))
		if maintenance_completed==0:
			if int(state.stock.parts)>0:
				state.stock.parts -= 1
				if _survival_res != null:
					_survival_res.consume_units("parts", 1)
				state.reliability = mini(100,int(state.reliability)+int(config.get("maintenance_repair",18)))
				state.pollution = maxi(0,int(state.pollution)-4)
				maintenance_completed=1
				var active_faults: Array = (state.get("facility_faults", {}) as Dictionary).keys()
				for facility_id in active_faults:
					resolve_facility_fault(str(facility_id), "maintenance_completed")
			else:
				_add_report("维护岗位", "inventory", "缺少维护件，工时已用，但无法完成更换。",[],"物资申请","没有材料不能凭空修复。")
		var parts_after:=int(state.get("stock",{}).get("parts",0))
		_record_maintenance_workers(maintenance_completed, int(state.reliability)-reliability_before, parts_before-parts_after)
	state.reliability = maxi(0,int(state.reliability)-6)
	state.pollution = clampi(int(state.pollution)+3,0,100)
	if int(state.reliability)<30:
		state.stock.water = maxi(0,int(state.stock.water)-2)
		if _survival_res != null:
			_survival_res.consume_units("water", 2)
		_add_report("设备片段", "environment", "供水设备低可靠性，部分清水在处理/留置中损失。",[],"设备警示","设备负担会跨段延续。")

func _water_arc_step(report_turn: int, deliveries: Dictionary, outputs: Dictionary) -> void:
	var entry: Dictionary = state.get("entry", {})
	var scenario_id := str(entry.get("scenario_id", state.get("scenario_id", "")))
	if scenario_id != "intake_emergency" or report_turn < 1 or report_turn > 3:
		return
	var beat: Dictionary = WATER_ARC.beat(scenario_id, report_turn)
	if beat.is_empty():
		return
	var alive_ids: Array = []
	var missing: Array = []
	var received := 0
	for p in state.residents:
		if bool(p.get("dead", false)):
			continue
		var pid := str(p.get("id", ""))
		alive_ids.append(pid)
		var delivery: Dictionary = deliveries.get(pid, {})
		if int(delivery.get("water", 0)) >= 1:
			received += 1
		else:
			missing.append(str(p.get("name", "居民")))
	var output_water := int(outputs.get("water", 0))
	var output_maintenance := int(outputs.get("maintenance", 0))
	var label := "饮水线 / 第%d段" % report_turn
	var text := ""
	var basis := "逐人配送、岗位批次与生存结算"
	var limit := "记录送达与资源变化，不替居民解释动机。"
	if report_turn == 1:
		text = "第一段：清水领取完成 %d/%d 人。" % [received, alive_ids.size()]
		if not missing.is_empty():text += " 未完成：%s。" % "、".join(missing)
		text += " 先处理当下配送差额。"
	elif report_turn == 2:
		text = "第二段：净水岗位批次 %d；维护岗位记录 %d；清水领取完成 %d/%d 人。" % [output_water, output_maintenance, received, alive_ids.size()]
		if not missing.is_empty():text += " 未完成：%s。" % "、".join(missing)
		text += " 本段把即时分配与后续供水能力分开记录。"
	else:
		text = "第三段交接：清水领取完成 %d/%d 人；净水批次 %d；维护岗位记录 %d。" % [received, alive_ids.size(), output_water, output_maintenance]
		if not missing.is_empty():text += " 未完成：%s。" % "、".join(missing)
		text += " 结果交给下一班复核。"
	var arc_state: Dictionary = state.get("water_arc", {})
	arc_state[str(report_turn)] = {"received": received, "alive": alive_ids.size(), "missing": missing.duplicate(), "water_output": output_water, "maintenance_output": output_maintenance, "turn": report_turn}
	state["water_arc"] = arc_state
	_add_report(label, "observation", text, missing.map(func(name): return _resident_id_by_name(name)), basis, limit, "", "observer")

func _resident_id_by_name(target: String) -> String:
	for p in state.residents:
		if str(p.get("name", "")) == target:return str(p.get("id", ""))
	return ""

func _distribution(board: Dictionary, outputs: Dictionary) -> Dictionary:
	_sync_stock_from_resources()
	var deliveries: Dictionary = {}
	var route = str(board.route)
	var served = 0
	var ids: Array = []
	for p in state.residents:
		if not bool(p.get("dead", false)):
			ids.append(str(p.id))
	if board.allocation == "need":
		ids.sort_custom(func(a,b): return int(resident(a).unmet)*30+int(resident(a).fatigue)>int(resident(b).unmet)*30+int(resident(b).fatigue))
	var proxy_capacity = int(outputs.aid)+int(outputs.care)
	for id in ids:
		var p = resident(id)
		var accessible = true
		var cause = ""
		if route == "standard" and p.preference == "quiet":
			accessible = false
			cause = "统一窗口与本人对拥挤/公开接触的顾虑不相容"
		elif route == "staggered" and p.preference == "quiet":
			# A quieter access path costs time and fatigue; it is not a free checkbox.
			p.fatigue = mini(100,int(p.fatigue)+3)
			_add_report(p.name+" / 错峰窗口", "inventory", "错峰后完成领取；多出的等待与绕行消耗了一段精力。",[id],"本人偏好与窗口时刻","降低同时暴露，不等于没有成本。")
		if state.isolation.has(id):
			accessible = int(outputs.care)>0
			cause = "隔离期间需要配送与照料工时"
		if route == "proxy" and p.preference == "quiet":
			accessible = proxy_capacity>0
			proxy_capacity = maxi(0,proxy_capacity-1)
			cause = "代领需要真实人物工时，不是自动运输"
		if accessible:
			var delivery: Dictionary
			if _survival_res != null:
				delivery = _survival_res.deliver_to_resident(1, 1)
			else:
				var got_food := 0
				var got_water := 0
				if int(state.stock.food) > 0:
					got_food = 1
					state.stock.food -= 1
				if int(state.stock.water) > 0:
					got_water = 1
					state.stock.water -= 1
				delivery = {"food": got_food, "water": got_water}
			var received := int(delivery.get("food", 0)) >= 1 and int(delivery.get("water", 0)) >= 1
			if received:
				p.unmet = 0
				deliveries[id] = delivery
				served += 1
				_add_report(p.name + " / 领取回执", "inventory",
					"本段配送确认：餐食 %d/1，清水 %d/1。" % [int(delivery.get("food",0)),int(delivery.get("water",0))],
					[id], "逐人配送结算记录", "记录的是送达数量，不代表实际饮用体验。", "", "observer")
			else:
				accessible = false
				cause = "真实库存或净水耗材不足"
				delivery["cause"] = cause
				deliveries[id] = delivery
		else:
			deliveries[id] = {"food": 0, "water": 0, "mode": "blocked", "cause": cause}
		if not accessible:
			# 生存层依据 deliveries 逐项处理 unmet 与疲劳；这里只记录配送结果。
			p.anger = mini(100,int(p.anger)+5)
			state.unserved += 1
			_add_report(p.name + " / 配给观察", "observation",
				"本段未完成领取：餐食 %d/1，清水 %d/1；记录原因：%s。" % [int(deliveries.get(id,{}).get("food",0)),int(deliveries.get(id,{}).get("water",0)),cause],
				[id], "逐人配送结算与窗口条件", "能说明送达结果和障碍，不能推断当事人的动机。", "", "observer")
		if board.allocation == "performance" and p.last_action in ["后撤 / 休息","拒绝 / 申诉"]:
			p.trust = maxi(0,int(p.trust)-3)
			state.autonomy -= 1
	_add_report("配给台 / 签收摘要", "inventory", "本段收到 %d / %d 人领取或配送确认。基本份额不按劳动资格取消；额外优先级仍可能造成事实排斥。" % [served,ids.size()],[],"接收确认","未签收的原因需逐项核查。")
	state["last_deliveries"] = deliveries.duplicate(true)
	if board.allocation == "performance":
		for p in state.residents:
			if p.last_action == "配给整理" and int(state.stock.food)>0:
				state.stock.food -= 1
				if _survival_res != null:
					_survival_res.consume_units("food", 1)
				_add_report("额外份额记录", "conflict", "在岗优先规则让 %s 获得额外份额。其贡献可见，不代表其他人的需要消失。" % p.name,[p.id],"配给规则","这是分配决策的后果，不是人格裁决。")
				break
	return deliveries

func _records(board: Dictionary, outputs: Dictionary) -> void:
	var mode = str(board.records)
	if int(outputs.archive)>0:
		state.evidence = mini(100,int(state.evidence)+int(outputs.archive)*3)
		var candidates: Array = []
		# 焦点人物从当前名册里按固定规则选，不再依赖硬编码 id。
		# 规则：第 shift 个焦点轮换，跳过已揭露完的人。
		for p in state.residents:
			if int(p.get("history_level", 0)) < 3 and (p.get("past", []) as Array).size() > 0:
				candidates.append(p)
		if not candidates.is_empty():
			var person: Dictionary = candidates[rng.randi_range(0,candidates.size()-1)]
			var past: Array = person.get("past", [])
			var lvl := mini(int(person.get("history_level", 0)), past.size() - 1)
			var fragment = str(past[lvl])
			person.history_level = int(person.get("history_level", 0)) + 1
			state.profile_notes[person.id].append(fragment)
			_add_report("限定核查 / "+person.name, "history", fragment,[person.id],"有来源的经历片段；非全知叙述","不得据一段经历解释此人的全部选择。")
	else:
		_add_report("档案窗口", "institution", "本段未完成独立核查。不能据默认空白认定居民陈述失实。",[],"岗位缺席记录","不免费提供所有材料。")
	if mode == "audit":
		if int(outputs.archive)>0:
			state.evidence = mini(100,int(state.evidence)+4)
			state.scrutiny += 2
			_add_report("版本核查", "archive", "核查发现：‘领取人’与‘最终接收者’、‘缺勤’与‘代班’不是同一字段。原件被保全，引用范围仍需本人授权。",["lin","wen"],"正式表格＋居民自述","可证明字段错位，不能推断每份材料都真实。")
		else:
			_add_report("复核回执", "archive", "你申请了限定复核，但没有配置核查工时；流程未完成。",[],"程序回执","申请不等于落实。")
	elif mode == "publish":
		if int(state.evidence)==0:
			_add_report("公开申请", "archive", "未取得可引用的材料，无法凭空公开原件；申请本身已被记录。",[],"材料缺失","先核查不意味着自动拥有公开权。")
			state.scrutiny += 3
		else:
			state.privacy_breaches += 1
			state.evidence = mini(100,int(state.evidence)+2)
			state.scrutiny += 10
			for p in state.residents:
				if p.fear in ["privacy","exposure"]:
					p.trust = maxi(0,int(p.trust)-9)
					p.anger = mini(100,int(p.anger)+8)
			_add_report("通讯回执 / 当事人异议", "conflict", "材料已扩散，无法免费撤回。部分人希望证据被看见，也有人没有同意披露私人经历。",["lin","wen","cen"],"传播回执与异议","公开不自动善，隐私代价不被数据收益抵销。")
	elif mode == "restrict":
		state.order += 7
		state.autonomy -= 5
		for p in state.residents:
			p.anger = mini(100,int(p.anger)+3)
		_add_report("上级值班留言", "institution", "未经授权的记录流通受到限制，可见的秩序得到恢复。",[],"机构口径","上级并不知道所有私下联系。")
		_add_report("居民联名便条", "relation", "你同时切断了申诉与互助的路径。我们会寻找其他方式留下自己的版本。",["cen","wen"],"集体陈述","互助内部对公开范围仍有分歧。")

func _collective_and_environment(outputs: Dictionary) -> void:
	if int(outputs.care)>0:
		var tired: Dictionary = state.residents[0]
		for p in state.residents:
			if p.fatigue>tired.fatigue:
				tired = p
		tired.fatigue = maxi(0,int(tired.fatigue)-9)
		tired.trust = mini(100,int(tired.trust)+3)
		_add_report("照料回执 / "+tired.name, "self", "有人为我留了时间与替代安排。这没有解释完我的处境，但改变了下一步可做的事。",[tired.id],"当事人反馈","支持不保证所有人认可或精神状态自动改善。")
	if int(outputs.liaison)>0:
		state.external = mini(100,int(state.external)+6)
		state.pollution = maxi(0,int(state.pollution)-3)
		_add_report("外部社区 / 接收回执", "external", "我们只接受有去向、资源与同意记录的转交；请不要把‘已转运’等同于问题消失。",["xu"],"外部当事方陈述","外部也有自主拒收的权利。")
	elif int(state.pollution)>35:
		state.external = maxi(0,int(state.external)-4)
		_add_report("外部社区 / 异议", "external", "污染与供给代价正在被推到基地边缘。我们拒绝无说明的继续接收。",[],"外部回函","没有配置协商工时，信息不足仍需承担后果。")
	var allies = 0
	for key in state.known_links:
		var pair = str(key).split(":")
		if pair.size()==2 and float(state.relationships[pair[0]][pair[1]])>=50:
			allies += 1
	if allies>=2 and state.turn>=2:
		_add_report("上级 / 风险名单", "institution", "持续出现的非正式档案联系被列为潜在反叛；建议拆散岗位与接触关系。",["lin","cen","wen"],"机构分类","网络存在不代表所有成员同意同一策略。")
	if state.turn==4:
		_add_report("封闭处理设施 / 门禁片段", "environment", "处理区仍锁着。转出表单有签章，却缺乏能追问的接收记录；你当前的权限不能把门后的全部过程变成知识。",[],"门禁与转运字段","不把未见空间当作猎奇奖励。")

func _closest(person_id: String) -> String:
	var best_id = ""
	var best_score = -1.0
	for other in state.relationships.get(person_id,{}):
		var score = float(state.relationships[person_id][other])
		if score>best_score:
			best_score = score
			best_id = other
	return best_id

func _link(from_id: String,to_id: String,delta: int) -> void:
	if from_id.is_empty() or to_id.is_empty() or from_id==to_id:
		return
	state.relationships[from_id][to_id] = clampi(int(state.relationships[from_id][to_id])+delta,0,100)
	var key = from_id+":"+to_id
	if not state.known_links.has(key):
		state.known_links.append(key)


## ── 关系维度与记忆 ────────────────────────────────────────────
## 一次沟通 = 改五维 + 留一条记忆。两件事必须同时发生：
## 只改数值，NPC 下次见面还是白纸；只留记忆，态度不会变。

## 沟通结果落到「他对你」的五维。返回 {dims, evaluation, note}
func apply_talk(pid: String, family: String, verb: String, weight: float = 1.0) -> Dictionary:
	if not state.has("relations"):
		state["relations"] = {}
	var store: Dictionary = state.relations
	var dims: Dictionary = REL.apply(store, pid, REL.YOU, family, verb, weight)
	var eval: Dictionary = REL.evaluate(dims)
	return {"dims": dims, "evaluation": eval, "note": str(REL.deltas_for(family, verb).get("note", ""))}


## 角色之间（不含管理者）：观察到的互动也能改维度，供事件与记忆使用
func apply_between(a_id: String, b_id: String, family: String, verb: String,
		weight: float = 1.0) -> Dictionary:
	if a_id == b_id:
		return {}
	if not state.has("relations"):
		state["relations"] = {}
	var store: Dictionary = state.relations
	var ab: Dictionary = REL.apply(store, a_id, b_id, family, verb, weight)
	var ba: Dictionary = REL.apply(store, b_id, a_id, family, verb, weight * 0.6)
	return {"a_to_b": ab, "b_to_a": ba}


## 说话时提到了某个在场的人：小幅改「他对那人」的维度，并留一条记忆。
## 幅度刻意小（亲近 +1 / 了解 +2）：提起过不等于关系变了。
func apply_mention(a_id: String, b_id: String) -> Dictionary:
	if a_id == "" or b_id == "" or a_id == b_id:
		return {}
	if not state.has("relations"):
		state["relations"] = {}
	return REL.apply_mention(state.relations, a_id, b_id)


## 他对你的当前维度评价（供人物页与对话窗显示一句话，不播报数值）
func relation_of(pid: String) -> Dictionary:
	if not state.has("relations"):
		state["relations"] = {}
	var dims: Dictionary = REL.get_dims(state.relations, pid, REL.YOU)
	return REL.evaluate(dims)


## 某一方向的原始维度（界面画量表用）
func relation_dims(pid: String, other_id: String = REL.YOU) -> Dictionary:
	if not state.has("relations"):
		state["relations"] = {}
	return REL.get_dims(state.relations, pid, other_id).duplicate()


## 记一条记忆。显著性低的先被挤掉，避免"最近吵架"被"上周分饭"顶掉。
func remember(pid: String, text: String, kind: String = "talk", salience: int = 1) -> void:
	var p: Dictionary = resident(pid)
	if p.is_empty() or text == "":
		return
	var mem: Array = p.get("memory", [])
	mem.append({"turn": int(state.turn) + 1, "kind": kind, "text": text,
		"salience": salience})
	while mem.size() > 8:
		var drop := 0
		var low := 999
		for i in range(mem.size()):
			var s := int((mem[i] as Dictionary).get("salience", 1))
			if s < low:
				low = s
				drop = i
		mem.remove_at(drop)
	p["memory"] = mem


## 进前文用的记忆摘要：先按显著性，再按时间近。兼容旧格式（event/action 字段）。
func memories_for(pid: String, limit: int = 5) -> Array:
	var p: Dictionary = resident(pid)
	if p.is_empty():
		return []
	var mem: Array = p.get("memory", [])
	var idx: Array = []
	for i in range(mem.size()):
		idx.append(i)
	idx.sort_custom(func(a, b):
		var sa := int((mem[a] as Dictionary).get("salience", 1))
		var sb := int((mem[b] as Dictionary).get("salience", 1))
		if sa != sb:
			return sa > sb
		return int(a) > int(b))
	var out: Array = []
	for i in idx:
		if out.size() >= limit:
			break
		var e: Dictionary = mem[i]
		var t := str(e.get("text", e.get("event", e.get("action", ""))))
		if t != "":
			out.append(t)
	return out

func _add_report(source: String, kind: String, text: String, people: Array, basis: String, limit: String, pair_id: String = "", speaker_kind: String = "") -> void:
	# 每条报告都带署名的说法：谁在说、说的话、这句话能覆盖到哪里。
	# speaker_kind 为空时按 kind 推断（institution 类报告归行政，self 类归在场者）。
	var sk := speaker_kind
	if sk == "":
		match kind:
			"self", "conflict", "care":
				sk = "resident"
			"survival":
				sk = "observer"
			_:
				sk = "institution"
	state.reports.append({"source":source,"kind":kind,"text":text,"people":people,
		"basis":basis,"limit":limit,"turn":int(state.turn)+1,
		"speaker_kind":sk,"pair_id":pair_id})

func _handover(board: Dictionary) -> void:
	var shift_index = int(state.shift)
	var attribution = str(board.get("attribution","unknown"))
	var narrative = "保留未知：不把未核实的原因写成确定事实。"
	if attribution == "individual":
		state.assessment = mini(100,int(state.assessment)+7)
		state.autonomy = maxi(0,int(state.autonomy)-4)
		narrative = "你把主要原因归到个体。评审更易闭合，但部分制度障碍失去署名。"
	elif attribution == "system":
		state.evidence = mini(100,int(state.evidence)+4)
		state.scrutiny = mini(100,int(state.scrutiny)+7)
		narrative = "你指出流程与配给条件，保留个体差异；上级要求额外说明。"
	var standard = ["参与＝同时到岗", "正常＝记录版本一致", "文明＝没有待处理异议"][mini(shift_index,2)]
	state.classification.append(standard)
	state.handover.append({"shift":shift_index,"standard":standard,"narrative":narrative,"axes":axes()})
	_add_report("交班评审 / 标准更替", "handover", "%s。%s 下一阶段的标准会改变，不能把今日评分当成永恒正常。" % [standard,narrative],[],"评审条款","晋升增加权限与监督；全流程仍将到达终局。")
	state.shift = mini(2,shift_index+1)

func axes() -> Dictionary:
	var trust_sum = 0
	for p in state.residents:
		trust_sum += int(p.trust)
	return {"assessment":int(state.assessment),"evidence":int(state.evidence),"order":int(state.order),"autonomy":int(state.autonomy),"external":int(state.external),"scrutiny":int(state.scrutiny),"trust":int(trust_sum/maxi(1,state.residents.size())),"unserved":int(state.unserved),"mutual_aid":int(state.mutual_aid),"pollution":int(state.pollution)}

## ─────────── 世界系统接线 ───────────

func _systems() -> RefCounted:
	if systems == null:
		systems = WORLD.new()
	return systems

func _systems_tick(board: Dictionary, actions: Dictionary, outputs: Dictionary, report_turn: int) -> Dictionary:
	var hub = _systems()
	if hub == null:
		return {}
	if not state.has("systems") or not (state.get("systems") is Dictionary):
		state["systems"] = hub.init_state()
	return hub.tick(state, board, actions, outputs, report_turn)

## 注入生成客户端（界面调用）。不注入也照常运行——世界事件退回确定性模板。
func set_chat_client(c) -> void:
	chat_client = c


## 世界事件：与"两人张力"的 emergence 不同，这里由**设施状态**逼出一件事。
## 三道闸：① 阈值命中 ② 本段还没有过 ③ 未处理事件没堆满。
func _world_event_step(report_turn: int) -> Dictionary:
	if not state.has("systems") or not (state.get("systems") is Dictionary):
		return {}
	var sys: Dictionary = state.systems
	var em: Dictionary = sys.get("emergence", {})
	var sev := float((em as Dictionary).get("severity_max", 0.0))
	var narrator: Dictionary = narrator_profile()
	var g: Dictionary = WEG.gate(state, sev, narrator)
	if not bool(g.get("open", false)):
		return {}
	# ② 每段最多 1 条
	if int(state.get("world_event_turn", -1)) == report_turn:
		return {}
	var top := str(g.get("top", ""))
	if top == "":
		return {}
	# ③ 未处理的已经堆满，就不再往里塞——玩家一次也只能处理一件事
	var pending: Array = (em as Dictionary).get("events", [])
	if pending.size() >= 4:
		return {}
	var people: Dictionary = WEG.pick_people(state, top)
	if people.is_empty():
		return {}
	var place := WEG.zone_label(int(people.get("a_zone", 0)))
	var composed: Dictionary = WEG.compose(top, str(people.get("a_name", "")),
		str(people.get("b_name", "")), place, chat_client, narrator)
	var ev: Dictionary = WEG.make_event(state, top, people, str(composed.get("text", "")),
		str(composed.get("source", "")), report_turn, narrator)
	pending.append(ev)
	em["events"] = pending
	sys["emergence"] = em
	state["systems"] = sys
	state["world_event_turn"] = report_turn
	if not state.has("world_events"):
		state["world_events"] = []
	(state.world_events as Array).append(ev.duplicate(true))
	_add_report("世界事件", "world", str(ev.get("text", "")),
		[str(ev.get("a", "")), str(ev.get("b", ""))],
		str(ev.get("source", "")), str(ev.get("limit", "")))
	return ev


## 给界面：本段各子系统的摘要（全部为真实计算值，不是占位）
func systems_summary() -> Dictionary:
	var sys: Dictionary = state.get("systems", {})
	if sys.is_empty():
		return WORLD.new().init_state().get("last_summary", {})
	return sys.get("last_summary", {})

## 给界面：当前未处理的事件（同时最多 MAX_PENDING 条，玩家只能处理其中一条）
func pending_events() -> Array:
	var sys: Dictionary = state.get("systems", {})
	return (sys.get("emergence", {}) as Dictionary).get("events", [])

## 给界面：某个事件的可选应对
func event_responses(event_id: String) -> Array:
	return _systems().responses_for(state, event_id)

## 玩家处理一个事件（消耗本段的一次机会）
func respond_event(event_id: String, response_id: String) -> Dictionary:
	return _systems().apply_response(state, event_id, response_id)

## 玩家自己写一句话当作应对
func respond_event_free_text(event_id: String, text: String) -> Dictionary:
	return _systems().apply_free_text(state, event_id, text)

## 给界面：社交记忆的可见层（谁记得什么、被转述成什么、成了什么舆情）
func social_view() -> Dictionary:
	var sys: Dictionary = state.get("systems", {})
	var s: Dictionary = sys.get("social", {})
	return {
		"sayings": s.get("sayings", []),
		"rumors": s.get("rumors", []),
		"public_opinion": s.get("public_opinion", []),
		"memory_counts": _memory_counts(s.get("memories", {})),
	}

func _memory_counts(memories: Dictionary) -> Dictionary:
	var out := {}
	for pid in memories:
		var m: Dictionary = memories[pid]
		out[str(pid)] = (m.get("entries", []) as Array).size()
	return out

## 给界面：经济-生存-经营的最近一段链路
func economy_view() -> Dictionary:
	var sys: Dictionary = state.get("systems", {})
	return (sys.get("economy", {}) as Dictionary).get("last", {})

func _finish() -> void:
	state.finished = true
	state.phase = "ending"
	var a = axes()
	var title = "评审完成，评审者不再完整"
	var career = "你达到了部分评审要求，却发现职位承诺的‘完整理解’从来无法兑现。"
	if int(a.assessment)>=65:
		career = "评审以合格或优秀接收了你的成果。职称可以上升，但它无法把你的责任和居民的经验统一成一份无矛盾证明。"
	else:
		career = "评审没有接收你期望的成果。你仍走到终局，失去的职称保证与保留下来的关系/记录不是同一种东西。"
	var community = "互助网络留下了零散联系，人们仍需决定是否相信彼此。"
	# 终局不写「客观总结」。每个结论都注名是谁的版本，并标出它覆盖不到哪里。
	if int(a.mutual_aid)>=8 and int(a.autonomy)>=40:
		community = "居民形成了不只依赖你代言的互助与记录路径；这不是完美自治，也不是你的奖章。"
	elif int(a.autonomy)<30:
		community = "可见冲突被压低，一些联系在限制中断裂；仍有人以沉默和绕行保住自己的版本。"
	var testimony = "你保留的材料仍有空白，终局不裁定任何人的全部真相。"
	if state.privacy_breaches>0:
		testimony += " 已公开的私人经历无法被一份善意总结撤回。"
	if state.coercions>0:
		testimony += " 强制记录中的每次签批都有具体的承担者。"
	var survival := {"any_death":false,"count":0,"survivors":state.residents.size(),"names":[],"text":"本段无死亡；这不等同于条件已经安全。"}
	if state.get("deaths", []).size() > 0:
		var names: Array = []
		for d in state.deaths:
			names.append(str(d.get("resident_name", "")))
		survival = {"any_death":true,"count":state.deaths.size(),"survivors":maxi(0,state.residents.size()-state.deaths.size()),"names":names,"text":"%d 名居民死亡（%s）。每例都记录了决定性环节与决策来源。" % [state.deaths.size(),"、".join(names)]}
	# 终局的三段话分别来自三个位置，不是同一个全知叙述者。
	var spokespeople := {
		"career": {"speaker": "institution", "label": "档案结论", "covers": "只覆盖写进档案的部分"},
		"community": {"speaker": "resident", "label": "在场者的版本", "covers": "只覆盖他看见的那几个人"},
		"testimony": {"speaker": "observer", "label": "值班记录的版本", "covers": "只覆盖记录时点在场的动作"},
	}
	state.ending = {"title":title,"career":career,"community":community,"testimony":testimony,"axes":a,"survival":survival,"spokespeople":spokespeople,"fixed":"必然破灭的是职称评审可以证明你是谁、以及你能在权力之外完整理解别人的幻想；死亡是真实的后果，不是预设的例外。","seed":state.seed}

func acknowledge_review() -> void:
	if not state.finished:
		state.phase = "planning"
		# 工时是「本段」资源：进入新的计划阶段就清零。
		# 不清的话做完一轮 4 小时就永久不能再动手 —— 这是段内资源，不是终身额度。
		for p in state.residents:
			p["hours_used"] = 0

func visible_profile(person_id: String) -> Dictionary:
	var p = resident(person_id)
	if p.is_empty():
		return {}
	return {"id":p.id,"name":p.name,"role":p.role,"skills":p.skills,"skill_note":p.skill_note,
		"boundary":p.boundary,"coping":p.coping,"fatigue":p.fatigue,
		"fatigue_source":"本人自报与工作时段估计；可能不完整","unmet":p.unmet,
		"last_action":p.last_action,"goal_public":str(p.get("goal_public", "")),"history":state.profile_notes[p.id].duplicate(),
		"institution_note":p.institution_note,"history_level":p.history_level,
		# 技能与目标必须透出，否则界面永远显示「还没有记录」
		"skills_detail":p.get("skills_detail",{}),
		"goals":p.get("goals",[]),
		"primary_skill":p.get("primary_skill","")}

func _portable_save_path(original_path: String) -> String:
	var directory := portable_save_directory
	if directory.is_empty():
		directory = OS.get_executable_path().get_base_dir().path_join("shift-data")
	return directory.path_join(original_path.get_file())

func save_game(path: String = "user://shift_save.json", allow_portable_fallback: bool = false) -> Error:
	state.rng_state = rng.state
	_sync_stock_from_resources()
	var target := path
	var file = FileAccess.open(target,FileAccess.WRITE)
	if file == null and (path == "user://shift_save.json" or allow_portable_fallback) and path.begins_with("user://") and not FileAccess.file_exists(path):
		var portable := _portable_save_path(path)
		var mkdir_error := DirAccess.make_dir_recursive_absolute(portable.get_base_dir())
		if mkdir_error == OK:
			target = portable
			file = FileAccess.open(target,FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	last_save_path = ProjectSettings.globalize_path(target)
	var save_state = state.duplicate(true)
	if _survival_res != null and _survival_res.resource != null:
		save_state["resource_state"] = {
			"stacks": _survival_res.resource.stacks.duplicate(true),
			"next_id": int(_survival_res.resource._next_id),
			"rng_state": str(_survival_res.resource.rng.state),
			"blocked_rooms": _survival_res.resource.blocked_rooms.duplicate(true),
		}
	# JSON numbers are doubles; encode full-width RNG state/seed as text.
	save_state.rng_state = str(rng.state)
	save_state.seed = str(state.seed)
	file.store_string(JSON.stringify(save_state))
	return OK

func load_game(path: String = "user://shift_save.json", allow_portable_fallback: bool = false) -> Error:
	var target := path
	if (path == "user://shift_save.json" or allow_portable_fallback) and path.begins_with("user://"):
		var portable := _portable_save_path(path)
		if FileAccess.file_exists(portable) and (not FileAccess.file_exists(path) or FileAccess.get_modified_time(portable) > FileAccess.get_modified_time(path)):
			target = portable
	if not FileAccess.file_exists(target):
		return ERR_FILE_NOT_FOUND
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(target))
	if not parsed is Dictionary or int(parsed.get("schema",0))!=SCHEMA:
		return ERR_FILE_CORRUPT
	# 名单人数由剧本决定（5–12），存档校验不能写死 6，否则 8 人局一读档就被判损坏。
	if not parsed.get("residents",null) is Array or parsed.residents.size() < 1 or not parsed.get("stock",null) is Dictionary:
		return ERR_FILE_CORRUPT
	state = parsed
	state["narrator"] = STORYTELLER.normalize(state.get("narrator", STORYTELLER.default_profile(int(state.get("seed", 0)))))
	if not state.has("facility_faults"): state["facility_faults"] = {}
	if not state.has("environment_events"): state["environment_events"] = []
	if not state.has("environment_revision"): state["environment_revision"] = 0
	# JSON decodes numbers as floats. Restore schema-defined integer counters;
	# do not round arbitrary decision scores or overwrite any past event.
	for key in ["schema","turn","shift","reliability","pollution","order","scrutiny","assessment","evidence","autonomy","external","coercions","privacy_breaches","unserved","mutual_aid","overreach","model_calls","environment_revision"]:
		if state.has(key): state[key] = int(state[key])
	for key in ["food","water","water_untreated","parts","filter","tool","raw_food","processed_food"]:
		state.stock[key] = int(state.stock.get(key,0))
		state.recorded_stock[key] = int(state.recorded_stock.get(key,0))
	for person in state.residents:
		for key in ["fatigue","privacy","trust","anger","solidarity","self_interest","history_level","completed","unmet","last_zone"]:
			person[key] = int(person.get(key,0))
	state.seed = int(state.seed)
	state.rng_state = int(state.rng_state)
	if _survival_res == null:
		_survival_res = preload("res://survival_layer.gd").new()
	var manifest: Dictionary = state.get("manifest", {})
	if manifest.is_empty():
		manifest = preload("res://room_graph_generator.gd").new().generate_versioned(int(state.seed))
	_survival_res.setup(int(state.seed), manifest)
	var resource_state: Dictionary = state.get("resource_state", {})
	if not resource_state.is_empty():
		_survival_res.resource.stacks = (resource_state.get("stacks", []) as Array).duplicate(true)
		_survival_res.resource._next_id = int(resource_state.get("next_id", 1))
		_survival_res.resource.rng.state = int(resource_state.get("rng_state", _survival_res.resource.rng.state))
		_survival_res.resource.set_blocked_rooms(resource_state.get("blocked_rooms", state.get("locked_rooms", {})))
	else:
		_survival_res.apply_starting_supplies(manifest, state.stock)
	rng.seed = int(state.seed)
	rng.state = int(state.rng_state)
	decision_overrides.clear()
	last_save_path = ProjectSettings.globalize_path(target)
	return OK
