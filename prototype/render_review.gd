extends SceneTree
const SIM=preload("res://sim.gd")
const VIEW=preload("res://world_view.gd")
func _initialize():
	call_deferred("_run")
func _run():
	var sim=SIM.new();sim.new_game(177162)
	for p in sim.state.residents:
		sim.state.locations[p.id]=sim.TASKS[sim.default_board().assignments[p.id].task].zone
	var v=VIEW.new()
	root.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.refresh(sim.state)
	await process_frame
	await process_frame
	await process_frame
	var image=v.viewport.get_texture().get_image()
	var error=image.save_png("D:/shift-pixel/prototype/art/render_review.png")
	print("RENDER_CAPTURE error="+str(error)+" size="+str(image.get_size()))
	quit(0 if error==OK else 1)
