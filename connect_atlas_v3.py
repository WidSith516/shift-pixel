from pathlib import Path
p=Path(r'D:\shift-pixel\prototype\sim.gd')
s=p.read_text(encoding='utf-8')
a=s.index('func evidence_graph_for(person_id: String) -> Dictionary:')
b=s.index('\nfunc _production(outputs: Dictionary)',a)
s=s[:a]+'''func evidence_graph_for(person_id: String) -> Dictionary:
\treturn preload("res://experience_atlas.gd").new().build(state,person_id)
'''+s[b:]
p.write_text(s,encoding='utf-8')
# Node ids/parents are now data-driven, with no closure counter aliasing.
print('Connected per-person experience atlas, preserving the simulation rules.')
