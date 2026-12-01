extends SceneTree
## pickup_capture — 待确认红点（抽屉）与确认卡两态出图
const DRAWER = preload("res://resource_drawer.gd")
const CARD = preload("res://pickup_card.gd")

func _shot(root: Viewport, tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	print("PAYLOAD %s %s" % [tag, Marshalls.raw_to_base64(img.save_png_to_buffer())])


func _initialize() -> void:
	var root := get_root()
	root.size = Vector2i(980, 640)
	var bg := ColorRect.new()
	bg.color = Color("101820")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)

	var d = DRAWER.new()
	root.add_child(d)
	await process_frame
	d.set_stocks({"food": 12, "water": 3, "parts": 0, "filter": 4, "tools": 6})
	d.set_pickups([
		{"id": "key_ring", "name": "钥匙串"},
		{"id": "radio_bits", "name": "电台残件"},
	])
	for i in range(2):
		await process_frame
	await _shot(root, "drawer_pending")
	d.queue_free()
	await process_frame

	var c = CARD.new()
	c.setup([
		{"id": "key_ring", "name": "钥匙串", "room": "门厅", "turn": 2,
			"rarity": "anomaly", "stack_used": 0, "stack_cap": 1},
	])
	get_root().add_child(c)
	for i in range(2):
		await process_frame
	await _shot(root, "pickup_card")
	quit(0)
