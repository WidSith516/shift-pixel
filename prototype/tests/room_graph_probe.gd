extends SceneTree
const GENERATOR=preload("res://room_graph_generator.gd")
const VALIDATOR=preload("res://room_graph_validator.gd")
const BASE=preload("res://building_room_graph.gd")
var failures:Array=[]
var passes:=0

func check(condition:bool,label:String) -> void:
 if condition:
  passes+=1
  print("ROOM_GRAPH PASS | "+label)
 else:
  failures.append(label)
  push_error("ROOM_GRAPH FAIL | "+label)

func _initialize() -> void:
 call_deferred("run")

func run() -> void:
 var validator=VALIDATOR.new()
 var seeds:Array=[0,1,2,3,4,7,17,42,99,256,999,177162]
 for seed in seeds:
  var manifest:Dictionary=GENERATOR.new().generate_versioned(seed)
  var issues:Array=validator.validate(manifest)
  if not issues.is_empty():print("ROOM_GRAPH_DIAGNOSTICS seed=",seed," ",issues)
  check(issues.is_empty(),"seed_%d_valid" % seed)
  check(str(manifest.get("schema",""))=="SHIFT-room-graph-v2" and int(manifest.get("floors",0))==2,"seed_%d_schema_and_floors" % seed)
  check(validator.canonical_json(manifest)==validator.canonical_json(GENERATOR.new().generate_versioned(seed)),"seed_%d_deterministic" % seed)
  check(int(manifest.get("major_room_count",0))==20 and int(manifest.get("resident_count",0))==8,"seed_%d_room_contract" % seed)
  check(manifest.get("rooms",[]).size()==24 and manifest.get("doors",[]).size()==24,"seed_%d_room_door_arrays" % seed)
  check(manifest.get("corridors",[]).size()>=5 and manifest.get("stairs",[]).size()==2,"seed_%d_corridor_stair_arrays" % seed)
  check(manifest.get("hotspots",[]).size()>=16 and manifest.get("obstacles",[]).size()>=20,"seed_%d_hotspots_and_furniture_obstacles" % seed)
  check(manifest.get("observer",{}).get("room_id","x")=="" and manifest.get("observer",{}).get("position",[]).size()==2,"seed_%d_observer_object" % seed)
  check(manifest.get("doors",[]).all(func(d):return str(d.get("wall","")) in ["n","s","e","w"]),"seed_%d_door_wall_enum" % seed)
  check(manifest.get("rooms",[]).all(func(r):return str(r.get("privacy","")) in ["public","permission","private","threshold"]),"seed_%d_privacy_enum" % seed)
 # 100+ deterministic seed sweep is the primary acceptance gate.
 var sweep_failures:=0
 for seed in range(100,420):
  var manifest:Dictionary=GENERATOR.new().generate_versioned(seed)
  var issues:Array=validator.validate(manifest)
  if not issues.is_empty():
   sweep_failures+=1
   if sweep_failures<=5:print("ROOM_GRAPH_SWEEP_DIAGNOSTICS seed=",seed," ",issues)
 check(sweep_failures==0,"seed_sweep_100_to_419_valid")
 # Bad fixtures must be rejected with actionable diagnostics.
 var base:Dictionary=GENERATOR.new().generate_versioned(424242)
 var missing_stair:Dictionary=base.duplicate(true)
 missing_stair.stairs.remove_at(0)
 check(validator.validate(missing_stair).any(func(issue):return str(issue).begins_with("public_stair_count")),"mutation_missing_stair_rejected_with_diagnostic")
 var outside:Dictionary=base.duplicate(true)
 for room_value in outside.rooms:
  if str(room_value.get("id",""))=="common_court":room_value.rect=[99.0,99.0,5.0,5.0]
 var outside_issues:Array=validator.validate(outside)
 check(outside_issues.any(func(issue):return str(issue).begins_with("room_out_of_shell")),"mutation_out_of_shell_rejected_with_diagnostic")
 var private_leak:Dictionary=base.duplicate(true)
 private_leak.edges.append({"id":"bad_private_public_edge","a":"private_01","b":"upper_ring_north","kind":"public_corridor","public":true,"clear_m":3.0,"access_keys":[]})
 var leak_issues:Array=validator.validate(private_leak)
 check(leak_issues.any(func(issue):return str(issue).contains("private_public_graph_leak") or str(issue).contains("private_graph_degree")),"mutation_private_shortcut_rejected_with_diagnostic")
 var door_missing:Dictionary=base.duplicate(true)
 door_missing.doors.pop_back()
 var door_issues:Array=validator.validate(door_missing)
 check(door_issues.any(func(issue):return str(issue).contains("room_door_reference_count") or str(issue).contains("private_door_count")),"mutation_door_missing_rejected_with_diagnostic")
 var corridor_block:Dictionary=base.duplicate(true)
 corridor_block.corridors[0].rect=[-20.0,-10.0,1.0,1.0]
 var corridor_issues:Array=validator.validate(corridor_block)
 check(corridor_issues.any(func(issue):return str(issue).contains("corridor_clearance") or str(issue).contains("floor_corridor_astar")),"mutation_corridor_blocked_rejected_with_diagnostic")
 var multi_private_door:Dictionary=base.duplicate(true)
 var extra_door:Dictionary=multi_private_door.doors[0].duplicate(true)
 extra_door.id="bad_extra_private_door";extra_door.room_id="private_01";extra_door.b="private_01";extra_door.kind="private_door";extra_door.public=false;extra_door.access_keys=["unit_a","resident_01"]
 multi_private_door.doors.append(extra_door)
 check(validator.validate(multi_private_door).any(func(issue):return str(issue).contains("private_door_count") or str(issue).contains("room_door_reference_count")),"mutation_private_multi_door_rejected_with_diagnostic")
 var preview:Dictionary=GENERATOR.new().preview_alteration(base,"event_maintenance_wait_backlog",2)
 check(bool(preview.get("accepted",false)) and preview.get("diagnostics",[]).is_empty(),"event_furniture_alteration_is_revalidated")
 var rejected:Dictionary=GENERATOR.new().preview_alteration(missing_stair,"event_bad_base",1)
 check(not bool(rejected.get("accepted",true)),"event_bad_base_rejected")
 var sample:Dictionary=GENERATOR.new().generate_versioned(424242)
 print("ROOM_GRAPH_MANIFEST_MARKER "+JSON.stringify({"schema":sample.schema,"floors":sample.floors,"shell":sample.shell,"major_room_count":sample.major_room_count,"resident_count":sample.resident_count,"room_count":sample.rooms.size(),"door_count":sample.doors.size(),"corridor_count":sample.corridors.size(),"stair_count":sample.stairs.size(),"obstacle_count":sample.obstacles.size(),"hotspot_count":sample.hotspots.size(),"valid":sample.valid,"seed_text":sample.seed_text}))
 print("ROOM_GRAPH SUMMARY | passes=%d failures=%d" % [passes,failures.size()])
 quit(0 if failures.is_empty() else 1)
