from pathlib import Path
p=Path(r'D:\shift-pixel\prototype\building_room_graph.gd')
s=p.read_text(encoding='utf-8')
a=s.index('func generate(input_seed: int, include_expansion: bool = false) -> Dictionary:')
b=s.index('func _xy(base: Vector2) -> Vector2:',a)
body='''func generate(input_seed: int, include_expansion: bool = false) -> Dictionary:
 seed=input_seed
 topology_variant=posmod(seed,4)
 floor_one_ring=_ring_for_variant(topology_variant)
 graph={"schema":"SHIFT-room-graph-v1","seed":seed,"variant":topology_variant,"floors":2,"rooms":ROOM_COUNT,"nodes":{},"edges":[],"rooms_manifest":[],"stations":[],"expansion":{}}
 nodes=graph.nodes
 edges=graph.edges
 rooms=[]
 diagnostics=[]
 _make_floor_one()
 _make_floor_two()
 _make_connectors()
 _make_public_ring_and_court()
 _make_private_thresholds()
 _make_hotspots()
 _make_event_expansion() if include_expansion else _set_locked_expansion()
 graph.rooms_manifest=rooms.duplicate(true)
 graph.edges=edges.duplicate(true)
 graph.stations=graph.get("stations",[]).duplicate(true)
 graph.variant=topology_variant
 var issues: Array=validate()
 graph["valid"]=issues.is_empty()
 graph["diagnostics"]=issues
 graph["route_summary"]=route_summary()
 return graph.duplicate(true)

func _ring_for_variant(variant:int) -> Array:
 var base:Array=["dining_kitchen","interview_a","movement","storage","display","maker","reading","interview_b","lounge","archive","maintenance"]
 var rotated:Array=[]
 var step=posmod(variant*3,base.size())
 for i in range(base.size()):rotated.append(base[(i+step)%base.size()])
 return rotated

'''
p.write_text(s[:a]+body+s[b:],encoding='utf-8')
print('Restored generate() body with ring variant selector.')
