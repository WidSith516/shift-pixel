extends Control

var target_rect := Rect2()
var card_rect := Rect2()
var arrow_start := Vector2.ZERO
var arrow_end := Vector2.ZERO
var dim_color := Color(0.025, 0.035, 0.045, 0.42)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if size.x <= 0 or size.y <= 0:
		return
	draw_rect(Rect2(Vector2.ZERO, size), dim_color)
	if target_rect.size.x > 0 and target_rect.size.y > 0:
		draw_style_box(_outline_box(Color("c7d9bd")), target_rect.grow(8.0))
		if arrow_start != Vector2.ZERO and arrow_end != Vector2.ZERO:
			draw_line(arrow_start, arrow_end, Color("e8bd79"), 3.0, true)
			var direction := (arrow_start - arrow_end).normalized()
			var side := Vector2(-direction.y, direction.x)
			var points := PackedVector2Array([
				arrow_start,
				arrow_start - direction * 14.0 + side * 7.0,
				arrow_start - direction * 14.0 - side * 7.0,
			])
			draw_colored_polygon(points, Color("e8bd79"))

func _outline_box(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0)
	box.border_color = color
	box.set_border_width_all(2)
	box.set_corner_radius_all(4)
	return box
