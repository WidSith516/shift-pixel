import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\sim.gd")
s = p.read_text(encoding="utf-8")
orig_len = len(s)

# ── 1. state 增加 systems 容器 ──
old = '''		"scene_tracks":{}, "scene_events":[], "scene_frames":[], "actor_positions":{}, "tutorial":{}, "tutorial_step":0,
		"degraded_roster": roster.is_empty()'''
new = '''		"scene_tracks":{}, "scene_events":[], "scene_frames":[], "actor_positions":{}, "tutorial":{}, "tutorial_step":0,
		# 世界系统总成的状态容器：涌现事件 / 社交记忆 / 经济链路。
		# 放在 state 里而不是成员变量上，存档与回放才能一起保存。
		"systems": WORLD.new().init_state(),
		"degraded_roster": roster.is_empty()'''
assert old in s, "state block not found"
s = s.replace(old, new, 1)

# ── 2. 成员与懒加载 ──
old2 = '''var audit = null'''
new2 = '''var audit = null
## 世界系统总成：涌现 / 社交记忆 / 经济 / 共病 / 动态响应的唯一接线点。
var systems = null'''
assert old2 in s
s = s.replace(old2, new2, 1)

# ── 3. preload 常量 ──
old3 = 'const SCHEMA'
new3 = 'const WORLD = preload("res://world_systems.gd")\nconst SCHEMA'
assert old3 in s
s = s.replace(old3, new3, 1)

# ── 4. execute 里接上 tick ──
old4 = '''	_records(board,outputs)
	_collective_and_environment(outputs)'''
new4 = '''	_records(board,outputs)
	_collective_and_environment(outputs)
	# ── 世界系统：把涌现 / 社交记忆 / 经济链路真正推进一段 ──
	# 这里只读实算、不扣库存（扣减仍由 _production / _distribution / _settle_survival 负责）。
	_systems_tick(board, actions, outputs, report_turn)'''
assert old4 in s
s = s.replace(old4, new4, 1)

# ── 5. 追加方法：放在 _finish 之前 ──
old5 = '''func _finish() -> void:'''
new5 = '''## ─────────── 世界系统接线 ───────────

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

func _finish() -> void:'''
assert old5 in s
s = s.replace(old5, new5, 1)

p.write_text(s, encoding="utf-8")
print("sim.gd patched, delta:", len(s) - orig_len)