extends Control
## Resident identity portrait, generated deterministically from the existing avatar data.
## It intentionally does not encode fatigue, diagnosis, trust, or current emotional state.
const BODY = preload("res://body_shape.gd")

static var _shade_table: Dictionary = {}
var person: Dictionary = {}
var selected := false

func _ready() -> void:
	custom_minimum_size = Vector2(36, 48)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_person(value: Dictionary) -> void:
	person = value
	var label := str(person.get("name", "居民"))
	var role := str(person.get("role", "居民"))
	tooltip_text = "%s · %s" % [label, role]
	queue_redraw()

func set_selected(value: bool) -> void:
	if selected == value:
		return
	selected = value
	queue_redraw()

func visual_signature() -> String:
	var avatar: Dictionary = person.get("avatar", {})
	return "%s|%s|%s|%s|%s" % [
		str(person.get("id", "")),
		str(avatar.get("head", {}).get("id", "")),
		str(avatar.get("hair", {}).get("id", "")),
		str(avatar.get("hair_color", {}).get("id", "")),
		str(avatar.get("clothing", {}).get("id", "")),
	]

func _draw() -> void:
	if person.is_empty() or size.x <= 0.0 or size.y <= 0.0:
		return
	var cell := minf(size.x / 18.0, size.y / 24.0)
	var origin := Vector2((size.x - cell * 18.0) * 0.5, (size.y - cell * 24.0) * 0.5)
	var avatar: Dictionary = person.get("avatar", {})
	var identity := str(person.get("id", person.get("name", "resident")))
	var bg_index := absi(identity.hash()) % 4
	var backgrounds := [Color("1a2a32"), Color("252d32"), Color("202f2b"), Color("2b2b31")]
	var bg: Color = backgrounds[bg_index]
	var outline := Color("49616a") if selected else Color("344a52")
	_draw_box(0, 0, 18, 24, bg, cell, origin)
	_draw_box(0, 0, 18, 1, outline, cell, origin)
	_draw_box(0, 23, 18, 1, outline, cell, origin)
	_draw_box(0, 0, 1, 24, outline, cell, origin)
	_draw_box(17, 0, 1, 24, outline, cell, origin)

	var clothes: Dictionary = avatar.get("clothing", {})
	var garment := _shade_color(str(clothes.get("shade", "work_b")), Color("59635d"))
	var garment_light := garment.lightened(0.16)
	var garment_dark := garment.darkened(0.22)
	var skin: Color = BODY.skin_tone_for(avatar)
	var hair_data: Dictionary = avatar.get("hair", {})
	var hair_shape := str(hair_data.get("shape", "cap"))
	var hair_color_data: Dictionary = avatar.get("hair_color", {})
	var hair_col := _color_from_hex(str(hair_color_data.get("color", "2a2320")), Color("2a2320"))
	var hair_dark := hair_col.darkened(0.24)

	# Neck and shoulders; the small crop follows the full-body avatar's clothing.
	_draw_box(7, 15, 4, 4, skin.darkened(0.04), cell, origin)
	_draw_box(3, 19, 12, 5, garment, cell, origin)
	_draw_box(4, 18, 10, 2, garment_light, cell, origin)
	_draw_box(7, 19, 4, 2, garment_dark, cell, origin)
	_draw_box(8, 20, 2, 3, garment.lightened(0.08), cell, origin)

	# Longer silhouettes remain recognizable, but do not cover the face rectangle.
	var hair_meta: Dictionary = avatar.get("hair", {})
	var covers_neck := bool(hair_meta.get("cover_neck", false))
	var covers_ears := bool(hair_meta.get("cover_ears", false))
	if covers_neck or hair_shape in ["drape", "drape_wave", "long", "braid", "dreads", "tail_back", "tail_low", "bob", "twin"]:
		_draw_box(4, 8, 2, 10, hair_dark, cell, origin)
		_draw_box(12, 8, 2, 10, hair_dark, cell, origin)
		if hair_shape in ["long", "drape", "drape_wave", "braid", "dreads", "twin"]:
			_draw_box(4, 16, 2, 4, hair_col, cell, origin)
			_draw_box(12, 16, 2, 4, hair_col, cell, origin)

	var head_id := str(avatar.get("head", {}).get("id", "head_block"))
	var face_x := 5
	var face_w := 8
	var face_y := 5
	var face_h := 10
	if head_id.contains("wide"):
		face_x = 4
		face_w = 10
	elif head_id.contains("tall"):
		face_y = 4
		face_h = 11
	elif head_id.contains("round"):
		face_x = 5
		face_w = 8
		face_h = 9
	_draw_box(face_x - 1, face_y + 2, 1, 3, skin.darkened(0.06), cell, origin)
	_draw_box(face_x + face_w, face_y + 2, 1, 3, skin.darkened(0.06), cell, origin)
	_draw_box(face_x, face_y, face_w, face_h, skin, cell, origin)
	_draw_box(face_x + 1, face_y + 2, face_w - 2, 1, skin.lightened(0.08), cell, origin)

	# Hair silhouette variations are structural identity cues, not emotional labels.
	if hair_shape in ["afro", "curly"]:
		_draw_box(3, 2, 12, 3, hair_dark, cell, origin)
		_draw_box(4, 1, 10, 5, hair_col, cell, origin)
		_draw_box(3, 4, 2, 4, hair_col, cell, origin)
		_draw_box(13, 4, 2, 4, hair_col, cell, origin)
	elif hair_shape == "hood":
		_draw_box(3, 2, 12, 4, garment_dark, cell, origin)
		_draw_box(4, 2, 10, 2, garment_light, cell, origin)
	elif hair_shape == "scarf":
		_draw_box(4, 2, 10, 4, garment, cell, origin)
		_draw_box(4, 5, 2, 7, garment_dark, cell, origin)
		_draw_box(12, 5, 2, 7, garment_dark, cell, origin)
	else:
		_draw_box(5, 2, 8, 3, hair_dark, cell, origin)
		_draw_box(5, 2, 8, 2, hair_col, cell, origin)
		_draw_box(5, 4, 2, 2, hair_col, cell, origin)
		_draw_box(11, 4, 2, 2, hair_col, cell, origin)
		if hair_shape in ["bun", "knot"]:
			_draw_box(8, 1, 3, 2, hair_col, cell, origin)
		elif hair_shape in ["tail_back", "tail_low", "ponytail"]:
			_draw_box(12, 5, 2, 2, hair_col, cell, origin)
		elif hair_shape == "twin":
			_draw_box(4, 9, 2, 5, hair_col, cell, origin)
			_draw_box(12, 9, 2, 5, hair_col, cell, origin)
		elif hair_shape == "braid":
			_draw_box(12, 10, 2, 7, hair_col, cell, origin)

	# Neutral face, deliberately independent of live fatigue, trust, or diagnosis.
	var eye_y := face_y + 5
	_draw_box(face_x + 2, eye_y, 1, 1, Color("263238"), cell, origin)
	_draw_box(face_x + face_w - 3, eye_y, 1, 1, Color("263238"), cell, origin)
	_draw_box(face_x + int(face_w / 2), eye_y + 1, 1, 2, skin.darkened(0.14), cell, origin)
	_draw_box(face_x + 3, face_y + face_h - 2, 2, 1, Color("604b46"), cell, origin)
	var cover: Dictionary = avatar.get("face_cover", {})
	if str(cover.get("id", "cover_none")) != "cover_none":
		_draw_box(face_x + 1, eye_y + 2, face_w - 2, 3, Color("687c7c"), cell, origin)
		_draw_box(face_x + 2, eye_y + 3, face_w - 4, 1, Color("8a9a93"), cell, origin)
	if covers_ears:
		_draw_box(face_x - 1, face_y + 4, 1, 3, hair_dark, cell, origin)
		_draw_box(face_x + face_w, face_y + 4, 1, 3, hair_dark, cell, origin)

	var accessory: Dictionary = avatar.get("accessory", {})
	if str(accessory.get("id", "acc_none")) in ["acc_lanyard", "acc_notebook"]:
		_draw_box(8, 19, 1, 4, Color("c39c62"), cell, origin)
	if selected:
		_draw_box(1, 1, 2, 1, Color("d9b983"), cell, origin)

func _draw_box(x: int, y: int, w: int, h: int, color: Color, cell: float, origin: Vector2) -> void:
	if color.a <= 0.0:
		return
	draw_rect(Rect2(origin + Vector2(float(x) * cell, float(y) * cell), Vector2(float(w) * cell, float(h) * cell)), color)

func _shade_color(key: String, fallback: Color) -> Color:
	if _shade_table.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/avatar/parts.json"))
		if parsed is Dictionary:
			_shade_table = (parsed as Dictionary).get("shades", {})
	var raw := str(_shade_table.get(key, ""))
	return _color_from_hex(raw, fallback) if not raw.is_empty() else fallback

func _color_from_hex(raw: String, fallback: Color) -> Color:
	var value := raw.strip_edges()
	if value.is_empty():
		return fallback
	if not value.begins_with("#"):
		value = "#" + value
	return Color(value)
