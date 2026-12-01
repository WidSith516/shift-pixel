from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\tests\visibility_probe.gd")
src = p.read_text(encoding="utf-8")
old = '''	var sim = SIM.new()
	sim.new_game(20261108)
	sim.state.residents = roster'''
new = '''	var sim = SIM.new()
	sim.new_game(20261108)
	# 用与入局链一致的注入方式：roster 替换 + relationships/profile_notes 重建
	sim.state.residents = roster
	sim.state.relationships = {}
	for p in roster:
		sim.state.relationships[str(p.id)] = {}
		for q in roster:
			if str(p.id) != str(q.id):
				sim.state.relationships[str(p.id)][str(q.id)] = 40
		sim.state.profile_notes[str(p.id)] = [str(p.get("boundary", ""))]
		sim.state.locations[str(p.id)] = 0'''
if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("probe fixed")
else:
    print("ANCHOR NOT FOUND")
