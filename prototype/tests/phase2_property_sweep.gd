extends SceneTree
## Multi-seed geometric / topological property sweep for SHIFT-room-graph-v2.
## Prints a machine-readable summary for the review package and exits non-zero on any violation.
const GENERATOR=preload("res://room_graph_generator.gd")
const VALIDATOR=preload("res://room_graph_validator.gd")
const BASE=preload("res://building_room_graph.gd")
const SEED_START:=1000
const SEED_COUNT:=300
## v3.0 生成器的走廊类型：主脊 + 双 lane + 横廊 + 端部连接 + 组团核心 + 二层外环。
## 旧版只有 ring/spur；契约 v0.3 起扩到这里，测试必须同步，否则会静默漂移。
const CORRIDOR_KINDS:=["ring","spur","lane","cross","spine","link","core"]
const CORRIDOR_MIN:=10
const CORRIDOR_MAX:=20
var failures:Array=[]
var stats:Dictionary={}

func _initialize() -> void:
	call_deferred("run")

func fail(label:String) -> void:
	failures.append(label)
	push_error("PHASE2_PROPERTY FAIL | "+label)

func note_key(key:String,value:Variant) -> void:
	if not stats.has(key):
		stats[key]=[]
	stats[key].append(value)

func min_max(key:String) -> Array:
	var values:Array=stats.get(key,[])
	if values.is_empty():return [null,null]
	var lo:float=float(values[0]);var hi:float=float(values[0])
	for v in values:
		lo=minf(lo,float(v));hi=maxf(hi,float(v))
	return [snappedf(lo,0.001),snappedf(hi,0.001)]

func run() -> void:
	var validator=VALIDATOR.new()
	var signatures:Dictionary={}
	var seeds_checked:=0
	var public_room_totals:Dictionary={}
	var route_summaries:Array=[]
	for offset in range(SEED_COUNT):
		var seed:int=SEED_START+offset
		var manifest:Dictionary=GENERATOR.new().generate_versioned(seed)
		var issues:Array=validator.validate(manifest)
		if not issues.is_empty():
			fail(("seed_%d_diagnostics:%s" % [seed,",".join(issues)]))
			continue
		seeds_checked+=1
		# Contract-level counts.
		if int(manifest.get("major_room_count",0))!=20:fail("seed_%d_major_count" % seed)
		if int(manifest.get("resident_count",0))!=8:fail("seed_%d_resident_count" % seed)
		if int(manifest.get("floors",0))!=2:fail("seed_%d_floors" % seed)
		if manifest.get("rooms",[]).size()!=24:fail("seed_%d_room_array" % seed)
		if manifest.get("doors",[]).size()!=24:fail("seed_%d_door_array" % seed)
		var corridors:Array=manifest.get("corridors",[])
		if corridors.size()<CORRIDOR_MIN or corridors.size()>CORRIDOR_MAX:
			fail("seed_%d_corridor_count:%d" % [seed,corridors.size()])
		for corridor in corridors:
			if not CORRIDOR_KINDS.has(str(corridor.get("kind",""))):
				fail("seed_%d_corridor_kind:%s=%s" % [seed,str(corridor.get("id","")),str(corridor.get("kind",""))])
		if manifest.get("stairs",[]).size()!=2:fail("seed_%d_stair_array" % seed)
		if manifest.get("spawn_anchors",[]).size()!=8:fail("seed_%d_spawn_array" % seed)
		if manifest.get("observer",{}).get("room_id","x")!="":fail("seed_%d_observer_room" % seed)
		# Geometry distributions.
		var signature:Array=[]
		for room in manifest.get("rooms",[]):
			var w=float(room.rect[2]);var d=float(room.rect[3])
			note_key("room_width",w);note_key("room_depth",d)
			if str(room.privacy)=="private":note_key("private_width",w);note_key("private_depth",d)
			if bool(room.major):note_key("door_offset",absf(float(room.doors[0].offset)))
			signature.append("%s:%.2fx%.2f" % [str(room.id),w,d])
		signature.sort()
		var sig_text="|".join(signature)
		signatures[sig_text]=int(signatures.get(sig_text,0))+1
		for door in manifest.get("doors",[]):note_key("door_width",float(door.width))
		for obstacle in manifest.get("obstacles",[]):note_key("obstacle_area",float(obstacle.rect[2])*float(obstacle.rect[3]))
		for corridor in manifest.get("corridors",[]):note_key("corridor_min_side",minf(float(corridor.rect[2]),float(corridor.rect[3])))
		var summary:Dictionary=manifest.get("route_summary",{})
		route_summaries.append(summary)
		var total:int=int(summary.get("public_room_total",0));public_room_totals[total]=int(public_room_totals.get(total,0))+1
		if int(summary.get("entrance_reachable_public_rooms",0))!=total:fail("seed_%d_not_all_public_rooms_reachable:%d/%d" % [seed,int(summary.get("entrance_reachable_public_rooms",0)),total])
		if not bool(summary.get("all_public_rooms_reachable_with_stair_a_closed",false)):fail("seed_%d_stair_a_closure_breaks_route" % seed)
		if not bool(summary.get("all_public_rooms_reachable_with_stair_b_closed",false)):fail("seed_%d_stair_b_closure_breaks_route" % seed)
		# Raster geometry（v3）：一层主脊↔北 lane 必须连通；二层外环北↔东必须连通。
		# 旧版找 upper_ring_* 节点——v3 根本没有这些节点，测试会直接崩，这是上一轮“300/300”失效的原因。
		var base:=BASE.new()
		var raster_pairs:Array=[[1,"spine","lane_north"],[2,"ring_north","ring_east"]]
		for pair in raster_pairs:
			var floor_index:int=int(pair[0])
			var grid:AStarGrid2D=base.build_grid(manifest,floor_index,"public",[])
			var nodes:Dictionary=manifest.get("nodes",{})
			if not (nodes.has(pair[1]) and nodes.has(pair[2])):
				fail("seed_%d_floor_%d_raster_node_missing" % [seed,floor_index])
				continue
			var a:Vector2=base.as_position(nodes[pair[1]].position)
			var b:Vector2=base.as_position(nodes[pair[2]].position)
			if base.grid_path(grid,a,b).is_empty():fail("seed_%d_floor_%d_raster" % [seed,floor_index])
		# Door clearance and obstacle separation are already covered by validator diagnostics; count them here as data.
		note_key("obstacle_count",manifest.get("obstacles",[]).size())
	# PCG variation must exceed mere template rotation.
	var unique_signatures:=signatures.size()
	if unique_signatures<SEED_COUNT/4:fail("pcg_variation_too_low:%d_unique_of_%d" % [unique_signatures,SEED_COUNT])
	# Determinism: same seed twice gives byte-identical canonical JSON.
	var probe_seed:int=SEED_START+7
	var a_text:String=validator.canonical_json(GENERATOR.new().generate_versioned(probe_seed))
	var b_text:String=validator.canonical_json(GENERATOR.new().generate_versioned(probe_seed))
	if a_text!=b_text:fail("determinism_probe")
	var report={
		"schema":"SHIFT-phase2-property-sweep-v1",
		"seed_start":SEED_START,
		"seed_count":SEED_COUNT,
		"seeds_checked":seeds_checked,
		"failures":failures,
		"unique_room_signatures":unique_signatures,
		"room_width_range":min_max("room_width"),
		"room_depth_range":min_max("room_depth"),
		"private_width_range":min_max("private_width"),
		"private_depth_range":min_max("private_depth"),
		"door_width_range":min_max("door_width"),
		"door_offset_abs_max":min_max("door_offset")[1],
		"obstacle_count_range":min_max("obstacle_count"),
		"obstacle_area_range":min_max("obstacle_area"),
		"corridor_min_side_range":min_max("corridor_min_side"),
		"public_room_total_values":public_room_totals,
		"all_public_rooms_reachable_with_stair_a_closed":route_summaries.all(func(s):return bool(s.get("all_public_rooms_reachable_with_stair_a_closed",false))),
		"all_public_rooms_reachable_with_stair_b_closed":route_summaries.all(func(s):return bool(s.get("all_public_rooms_reachable_with_stair_b_closed",false))),
	}
	print("PHASE2_PROPERTY_SWEEP_JSON "+JSON.stringify(report))
	print("PHASE2_PROPERTY SUMMARY | seeds=%d unique_signatures=%d failures=%d" % [seeds_checked,unique_signatures,failures.size()])
	quit(0 if failures.is_empty() else 1)
