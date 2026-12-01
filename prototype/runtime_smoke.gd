extends RefCounted
var failures: Array = []
var results: Dictionary = {}

func _same_stock(a: Dictionary, b: Dictionary) -> bool:
	return a.size() == b.size() and a == b

func check(ok: bool, key: String) -> void:
	results[key] = ok
	if not ok: failures.append(key)
	print("SMOKE "+key+"="+str(ok))

func frames(main: Control, count: int = 6) -> void:
	for i in range(count): await main.get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw

func capture(main: Control, label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	print("PNG_BEGIN "+label)
	print(Marshalls.raw_to_base64(main.get_viewport().get_texture().get_image().save_png_to_buffer()))
	print("PNG_END "+label)

func run(main: Control) -> void:
	await frames(main)
	main.intro_panel.visible = false
	await frames(main)
	check(main.sim.state.residents.size()>=5,"resident_workers:%d" % main.sim.state.residents.size())
	check(main.world.chunk.get_child_count()>0,"material_batches_created")
	capture(main,"packaged_game")
	main._execute_plan()
	check(int(main.sim.state.turn)==1 and main.sim.state.phase=="review","ui_execute_segment")
	# Use a dedicated smoke save, never overwrite the player's real save.
	var before = main.sim.state.duplicate(true)
	var save_error = main.sim.save_game("user://runtime_smoke_save.json")
	check(save_error==OK,"save_file")
	if save_error==OK:
		main.sim.state.turn=88
		var load_error=main.sim.load_game("user://runtime_smoke_save.json")
		check(load_error==OK and int(main.sim.state.turn)==int(before.turn),"load_turn")
		check(_same_stock(main.sim.state.stock,before.stock),"load_stock")
		if not _same_stock(main.sim.state.stock,before.stock): print("STOCK_COMPARE saved="+JSON.stringify(before.stock)+" loaded="+JSON.stringify(main.sim.state.stock))
		check(str(main.sim.state.rng_state)==str(before.rng_state),"load_rng_exact")
	main._open_asset_gallery()
	await frames(main)
	var layer=main.get_child(main.get_child_count()-1)
	var gallery=layer.get_child(0)
	var loaded=0
	for record in gallery.records:
		if record.get("code","")=="candidate_review":
			gallery._select_record(record)
			if gallery.image_preview.texture!=null: loaded+=1
	check(loaded==6,"six_review_images_decode")
	check(gallery.records.filter(func(r):return r.get("code","")=="exclude_meme").size()==18,"eighteen_memes_excluded")
	await frames(main)
	capture(main,"packaged_reference")
	gallery.closed.emit()
	await frames(main)
	main._open_visual_lab()
	await frames(main)
	layer=main.get_child(main.get_child_count()-1)
	var lab=layer.get_child(0)
	lab.view.set_view_mode("materials")
	await frames(main)
	check(lab.view.material_table.size()>=8,"pbr_material_library")
	check(lab.view.material_library.textures.size()==24,"twenty_four_pbr_maps")
	capture(main,"packaged_materials")
	lab.closed.emit()
	await frames(main)
	for i in range(1,9):
		main._next_segment()
		main._execute_plan()
		check(int(main.sim.state.turn)==i+1,"ui_segment_"+str(i+1))
	await frames(main)
	check(main.sim.state.finished and main.ending_panel.visible,"ui_reaches_multiaxis_ending")
	capture(main,"packaged_ending")
	# Do not erase accumulated progress in the user's normal session: smoke runs
	# only in a separate --smoke-test process.
	main._new_run(177162)
	check(main.sim.state.turn==0 and main.sim.state.evidence==0 and main.sim.state.handover.is_empty(),"new_run_no_progress_carryover")
	print("RUNTIME_SMOKE_JSON "+JSON.stringify({"schema":1,"results":results,"failures":failures,"rendering":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),"user_data_dir":OS.get_user_data_dir()}))
	var tree=main.get_tree()
	# Schedule shutdown before freeing the Control whose _ready awaits this
	# RefCounted runner; otherwise the coroutine can be cancelled before quit.
	tree.call_deferred("quit",0 if failures.is_empty() else 1)
	main.queue_free()
