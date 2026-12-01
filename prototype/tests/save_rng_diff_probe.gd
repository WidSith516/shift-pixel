extends SceneTree
const SHELL=preload("res://game_shell.gd")
func _initialize()->void:call_deferred("run")
func run()->void:
 var sh=SHELL.new();sh.apply_entry_payload({"world_seed":20261108,"starting_supplies":{"food":24,"water":24,"parts":4}});root.add_child(sh)
 await process_frame
 await process_frame
 sh.test_mode=true;sh._close_modal();sh._begin_segment()
 for i in range(700):
  if not sh.ecology.running:break
  sh.ecology.advance(0.05)
 if sh.sim.state.phase=="review":sh._next_segment()
 var path=ProjectSettings.globalize_path("res://.godot/rng_save_diff.json")
 var error:int=sh.sim.save_game(path)
 var before:Dictionary=sh.sim.state.duplicate(true)
 var clone=preload("res://sim.gd").new()
 var loaded:int=clone.load_game(path)
 print("SAVE DIFF | ",JSON.stringify({"save":error,"load":loaded,"before_stock":before.stock,"after_stock":clone.state.stock,"before_rng":str(before.rng_state),"after_rng":str(clone.state.rng_state),"stock_equal":before.stock==clone.state.stock,"rng_equal":str(before.rng_state)==str(clone.state.rng_state)}))
 sh.queue_free();quit(0)
