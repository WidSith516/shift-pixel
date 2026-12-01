extends SceneTree
## 快速冒烟：v3 生成器能否产出结构合法的一层/二层。
const GEN = preload("res://room_graph_generator_v3.gd")

func _initialize() -> void:
	var g = GEN.new()
	var m: Dictionary = g.generate_versioned(20261108)
	var rooms: Array = m.get("rooms", [])
	var corridors: Array = m.get("corridors", [])
	print("SEED ", m.get("seed_text"), " version=", m.get("generator_version"))
	print("rooms=", rooms.size(), " major=", m.get("major_room_count"), " doors=", m.get("doors", []).size())
	print("corridors=", corridors.size(), " clusters=", m.get("clusters", []).size(), " stairs=", m.get("stairs", []).size())
	print("obstacles=", m.get("obstacles", []).size(), " hotspots=", m.get("hotspots", []).size())
	print("validation=", m.get("validation", []))
	for c in m.get("clusters", []):
		print("  cluster ", c.get("id"), " floor=", c.get("floor"), " hall=", c.get("hall_id"), " rooms=", c.get("room_ids", []).size())
	for r in rooms:
		print("  room ", r.get("id"), " tier_area=", r.get("area_m2"), " privacy=", r.get("privacy"), " cluster=", r.get("cluster_id"), " doors=", r.get("door_ids", []).size())
	quit(0)