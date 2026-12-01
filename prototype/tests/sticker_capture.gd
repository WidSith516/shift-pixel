extends SceneTree
## sticker_capture — 贴纸可视验收：注入 4 个不同等级的居民，截取居民表

const DOCK = preload("res://data_dock.gd")

var _out := 0

func _initialize() -> void:
	var root := get_root()
	root.size = Vector2i(900, 420)
	var bg := ColorRect.new()
	bg.color = Color("141c24")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)

	var dock = DOCK.new()
	root.add_child(dock)
	dock.position = Vector2(20, 16)
	dock.size = Vector2(520, 380)
	dock.build([])
	await process_frame

	var rows := [
		{"id": "r1", "name": "李长治", "role": "居民", "role_short": "居民",
			"room": "餐厨", "status": "配给整理", "fatigue": 62, "trust": 38,
			"sev": 1, "sev_count": 1, "sev_fresh": true, "sev_type": "misread"},
		{"id": "r2", "name": "Vivi Costa", "role": "居民", "role_short": "居民",
			"room": "档案", "status": "档案复核", "fatigue": 44, "trust": 55,
			"sev": 2, "sev_count": 3, "sev_fresh": true, "sev_type": "seize"},
		{"id": "r3", "name": "古海堂", "role": "居民", "role_short": "居民",
			"room": "维修", "status": "供水值守", "fatigue": 71, "trust": 22,
			"sev": 3, "sev_count": 2, "sev_fresh": true, "sev_type": "avoid"},
		{"id": "r4", "name": "Alex Dubois", "role": "居民", "role_short": "居民",
			"room": "公区", "status": "对外联络", "fatigue": 30, "trust": 61,
			"sev": 4, "sev_count": 1, "sev_fresh": true, "sev_type": "boundary"},
		{"id": "r5", "name": "钟碧云", "role": "居民", "role_short": "居民",
			"room": "私室", "status": "看护", "fatigue": 25, "trust": 44,
			"sev": 3, "sev_count": 4, "sev_fresh": false, "sev_type": "conflict"},
		{"id": "r6", "name": "胡予安", "role": "居民", "role_short": "居民",
			"room": "私室", "status": "看护", "fatigue": 48, "trust": 50,
			"sev": 0, "sev_count": 0, "sev_fresh": false, "sev_type": "conflict"},
	]
	dock.refresh({"residents": rows, "rooms": {"1": 2}, "kpis": {"assessment": 48, "order": 61, "scrutiny": 33, "reliability": 74, "pollution": 22, "attendance": 75}, "selected": ""})
	for i in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img = img.get_region(Rect2i(Vector2i(0, 0), Vector2i(900, 420)))
	print("STICKERS saved | %d" % _out)
	print("PAYLOAD stickers_sheet %s" % Marshalls.raw_to_base64(img.save_png_to_buffer()))
	quit(0)
