import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\game_shell.gd")
lines = p.read_text(encoding="utf-8").splitlines()

start = next(i for i, l in enumerate(lines) if l.startswith("func _apply_entry"))
end = next(i for i in range(start, len(lines)) if "profile_notes" in lines[i] and "boundary" in lines[i])
print("replacing lines", start + 1, "..", end + 1)
for i in range(start, end + 1):
    print("  -", lines[i][:70])

new = '''func _apply_entry(payload: Dictionary) -> void:
 var world_seed: int = int(payload.get("world_seed", 177162))
 # 名单直接交给 new_game：不再"先造默认人物再整体替换"。
 # 替换法会把 actor_positions / known_links / rng 状态留在被丢弃的那批人身上，
 # 主流程的人数也就永远由代码里的默认值决定，而不是剧本。
 var incoming: Array = payload.get("roster", [])
 sim.new_game(world_seed, incoming)
 if not incoming.is_empty() and sim.state.relationships.is_empty():
  for p in sim.state.residents:
   sim.state.relationships[str(p.id)] = {}
   for q in sim.state.residents:
    if str(p.id) != str(q.id):
     sim.state.relationships[str(p.id)][str(q.id)] = 40
   sim.state.profile_notes[str(p.id)] = [str(p.get("boundary", ""))]
   sim.state.locations[str(p.id)] = 0'''.splitlines()

lines[start:end + 1] = new
p.write_text("\n".join(lines) + "\n", encoding="utf-8")
print("patched, total lines", len(lines))