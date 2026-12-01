extends SceneTree
const SIM=preload("res://sim.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var s=SIM.new()
	s.new_game(918273)
	var board=s.default_board()
	s.execute(board)
	var original_turn:=int(s.state.turn)
	var original_resource:Dictionary=s._survival_res.stocks_actual()
	var locked:Dictionary={"room_probe":true}
	s.state["locked_rooms"]=locked
	s._survival_res.resource.set_blocked_rooms(locked)
	var original_blocked:Dictionary=s._survival_res.resource.blocked_rooms.duplicate(true)
	print("PERSIST_BEFORE turn=%d resource=%s blocked=%s" % [original_turn,JSON.stringify(original_resource),JSON.stringify(original_blocked)])
	var probe_path: String = ProjectSettings.globalize_path("res://.godot/persistence_probe.json")
	var err=s.save_game(probe_path)
	var original_stock:Dictionary=s.state.stock.duplicate(true)
	var ok: bool = err==OK
	var load_err:=ERR_FILE_CORRUPT
	if ok:
		s.state.turn=8
		load_err=s.load_game(probe_path)
		ok=load_err==OK
		ok=ok and int(s.state.turn)==original_turn
		ok=ok and s.state.stock==original_stock
		ok=ok and s._survival_res != null
		ok=ok and s._survival_res.stocks_actual()==original_resource
		ok=ok and s._survival_res.resource.blocked_rooms==original_blocked
		print("PERSIST_STOCK_EXPECT="+JSON.stringify(original_stock)+" GOT="+JSON.stringify(s.state.stock))
		print("PERSIST_COMPARE turn=%s stock=%s resource=%s blocked=%s" % [str(int(s.state.turn)==original_turn),str(s.state.stock==original_stock),str(s._survival_res.stocks_actual()==original_resource),str(s._survival_res.resource.blocked_rooms==original_blocked)])
	print("PERSIST_SAVE_ERROR="+str(err))
	print("PERSIST_LOAD_ERROR="+str(load_err))
	print("PERSIST_RESOURCE="+JSON.stringify(s._survival_res.stocks_actual() if s._survival_res != null else {}))
	print("PERSIST_BLOCKED="+JSON.stringify(s._survival_res.resource.blocked_rooms if s._survival_res != null else {}))
	print("PERSIST_MATCH="+str(ok))
	quit(0 if ok else 1)
