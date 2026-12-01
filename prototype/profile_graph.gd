extends Control

var profile: Dictionary = {}
var low_effects = false

func _ready() -> void:
	custom_minimum_size = Vector2(270,190)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_profile(data: Dictionary, reduced: bool = false) -> void:
	profile = data.duplicate(true)
	low_effects = reduced
	queue_redraw()

func _draw() -> void:
	var center = size/2
	var radius = minf(size.x,size.y)*0.38
	for ring in range(1,4):
		draw_arc(center,radius*float(ring)/3,0,TAU,64,Color("263c48"),1.0)
	if profile.is_empty():
		return
	var color = Color("78b5ad")
	var id_hash = absi(str(profile.get("id","")).hash())
	var points = PackedVector2Array()
	var fatigue = float(profile.get("fatigue",0))/100.0
	for i in range(6):
		var a = -PI/2+float(i)*TAU/6.0
		var value = 0.42+float((id_hash >> (i*3))%7)*0.045
		if i==0:
			value = 0.25+fatigue*0.7
		if i==3:
			value = 0.3+float(profile.get("history_level",0))*0.18
		var endpoint = center+Vector2(cos(a),sin(a))*radius
		draw_line(center,endpoint,Color("2e4754"),1.0)
		points.append(center+Vector2(cos(a),sin(a))*radius*value)
	var fill = color
	fill.a = 0.16
	draw_colored_polygon(points,fill)
	for i in range(points.size()):
		draw_line(points[i],points[(i+1)%points.size()],color,2.0)
		draw_circle(points[i],3.0,color)
		if not low_effects:
			var v = points[i]-center
			for branch in [-1.0,1.0]:
				var origin = center+v*0.6
				draw_line(origin,origin+v.rotated(branch*0.48)*0.28,Color("4c827f"),1.0)
	# This abstract shape has no diagnosis/trait decoder; only labelled reads in UI
	# are actionable. Its geometric variation helps identify a dossier, not a soul.
