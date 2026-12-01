extends SceneTree
const DRAWER = preload("res://resource_drawer.gd")
func _initialize() -> void:
	var root := get_root()
	root.size = Vector2i(300, 620)
	var bg := ColorRect.new()
	bg.color = Color("0b1116")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var d = DRAWER.new()
	root.add_child(d)
	d.position = Vector2(8, 6)
	d.size = Vector2(284, 600)
	await process_frame
	d.set_collectibles([
		{"id": "filter_cart", "name": "滤芯", "count": 2, "rarity": "common"},
		{"id": "pump_part", "name": "水泵零件", "count": 3, "rarity": "common"},
		{"id": "ration_pack", "name": "干粮包", "count": 5, "rarity": "common"},
		{"id": "chem_bottle", "name": "化学品", "count": 1, "rarity": "uncommon"},
		{"id": "wrench", "name": "扳手", "count": 1, "rarity": "common"},
		{"id": "key_ring", "name": "钥匙串", "count": 1, "rarity": "anomaly"},
	])
	for i in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	print("PAYLOAD collect_drawer %s" % Marshalls.raw_to_base64(img.save_png_to_buffer()))
	quit(0)
