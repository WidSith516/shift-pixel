import pathlib

# ── 3. game_shell._apply_entry：把名单作为参数传给 new_game，而不是事后替换 ──
p = pathlib.Path(r"D:\shift-pixel\prototype\game_shell.gd")
s = p.read_text(encoding="utf-8")
orig = len(s)

old = '''func _apply_entry(payload: Dictionary) -> void:
	var world_seed: int = int(payload.get("world_seed", 177162))
	sim.new_game(world_seed)
	# 鐢ㄦ崗浜轰骇鍑虹殑鍚嶅崟鏇挎崲榛樿鍏汉
	var incoming: Array = payload.get("roster", [])
	if not incoming.is_empty():
		sim.state.residents = incoming.duplicate(true)
		sim.state.relationships = {}
		for p in sim.state.residents:
			sim.state.relationships[str(p.id)] = {}
			for q in sim.state.residents:
				if str(p.id) != str(q.id):
					sim.state.relationships[str(p.id)][str(q.id)] = 40
			sim.state.profile_notes[str(p.id)] = [str(p.get("boundary", ""))]
			sim.state.locations[str(p.id)] = 0'''
new = '''func _apply_entry(payload: Dictionary) -> void:
	var world_seed: int = int(payload.get("world_seed", 177162))
	# 名单直接交给 new_game：不再"先造 6 个默认人物再整体替换"。
	# 替换法会把 actor_positions / known_links / rng 状态留在被丢弃的那批人身上。
	var incoming: Array = payload.get("roster", [])
	sim.new_game(world_seed, incoming)
	# 关系初值：剧本给了 roster 就用它，否则保留 new_game 的成对随机
	if not incoming.is_empty() and sim.state.relationships.is_empty():
		for p in sim.state.residents:
			sim.state.relationships[str(p.id)] = {}
			for q in sim.state.residents:
				if str(p.id) != str(q.id):
					sim.state.relationships[str(p.id)][str(q.id)] = 40'''
assert old in s, "apply_entry block not found"
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8")
print("apply_entry patched, delta:", len(s) - orig)