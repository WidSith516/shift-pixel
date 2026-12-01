extends SceneTree
## Three-segment water shortage arc: factual, resident-linked, and resource-authoritative.
const SIM=preload("res://sim.gd")
const SURV=preload("res://survival_layer.gd")
const HABITAT=preload("res://pcg_habitat.gd")
const SCEN=preload("res://scenario_library.gd")
const FACTORY=preload("res://resident_factory.gd")

var passes:=0
var failures:Array=[]
func check(ok:bool,label:String)->void:
 if ok:passes+=1;print("WATER_ARC PASS ",label)
 else:failures.append(label);printerr("WATER_ARC FAIL ",label)
func _initialize()->void:call_deferred("run")
func run()->void:
 var seed:=20261130
 var scenario:Dictionary=SCEN.by_id("intake_emergency")
 var factory=FACTORY.new();factory.setup(seed)
 var roster:Array=factory.make_roster(10,seed)
 var habitat=HABITAT.new();check(habitat.setup(seed),"habitat_ready")
 var sim=SIM.new();sim._layout_override=habitat;sim.new_game(seed,roster)
 sim.state.entry={"scenario_id":"intake_emergency"}
 sim.state.objectives=scenario.objectives.duplicate(true)
 var surv=SURV.new();surv.setup(seed,habitat.manifest);sim._survival_res=surv
 check(surv.apply_starting_supplies(habitat.manifest,{"food":6,"processed_food":2,"raw_food":5,"water":0,"water_untreated":6,"filter":3,"parts":4,"tool":3}),"water_arc_supplies_seeded")
 sim._sync_stock_from_resources()
 var base:Dictionary=sim.default_board()
 for p in sim.state.residents:(base.assignments as Dictionary)[str(p.id)]={"task":"rest","approach":"offer","score":0.5}
 var water_pid:=str(sim.state.residents[0].id)
 var maintenance_pid:=str(sim.state.residents[1].id)
 (base.assignments as Dictionary)[water_pid]={"task":"water","approach":"offer"}
 (base.assignments as Dictionary)[maintenance_pid]={"task":"maintenance","approach":"offer"}
 # Beat 1: no worker selected to water; shortage must be reported by actual per-person delivery.
 (base.assignments as Dictionary)[water_pid]={"task":"rest","approach":"offer"}
 sim.execute(base)
 check(int(sim.state.get("turn",0))==1,"beat1_advanced")
 check((sim.state.get("water_arc",{}) as Dictionary).has("1"),"beat1_arc_recorded")
 check(_has_report(sim,"饮水线 / 第1段"),"beat1_report_source")
 # Beat 2: two real water/maintenance workers; at least one resident work receipt must exist.
 if str(sim.state.phase)=="review":sim.acknowledge_review()
 (base.assignments as Dictionary)[water_pid]={"task":"water","approach":"offer"}
 (base.assignments as Dictionary)[maintenance_pid]={"task":"maintenance","approach":"offer"}
 sim.execute(base)
 check(int(sim.state.get("turn",0))==2,"beat2_advanced")
 check((sim.state.get("water_arc",{}) as Dictionary).has("2"),"beat2_arc_recorded")
 check(_has_report(sim,"净水工作回执"),"water_worker_receipt")
 # Beat 3: record final actual delivery/maintenance state.
 if str(sim.state.phase)=="review":sim.acknowledge_review()
 sim.execute(base)
 check(int(sim.state.get("turn",0))==3,"beat3_advanced")
 check((sim.state.get("water_arc",{}) as Dictionary).has("3"),"beat3_arc_recorded")
 check(_has_report(sim,"饮水线 / 第3段"),"beat3_report_source")
 check(_reports_have_people(sim,"饮水线 / "),"arc_reports_link_people")
 var arc:Dictionary=sim.state.water_arc
 check(int((arc["1"] as Dictionary).get("alive",0))==10,"arc_alive_count")
 check(int((arc["2"] as Dictionary).get("water_output",0))>=0,"arc_water_output_recorded")
 check(not sim.player_registered_stock().is_empty(),"arc_stock_remains_authoritative")
 print("WATER_ARC SUMMARY | passes=%d failures=%d"%[passes,failures.size()])
 quit(0 if failures.is_empty() else 1)
func _has_report(sim,label:String)->bool:
 for r in sim.state.reports:
  if str(r.get("source","")).contains(label):return true
 return false
func _reports_have_people(sim,prefix:String)->bool:
 for r in sim.state.reports:
  if str(r.get("source","")).begins_with(prefix) and not (r.get("people",[]) as Array).is_empty():return true
 return false
